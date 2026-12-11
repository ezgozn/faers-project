{{ config(materialized='view') }}

with drugs as (

    select
        primary_id,
        quarter,
        drug_sequence_number,

        case
            when upper(trim(active_ingredient)) in (
                '', 'UNKNOWN', 'UNK', 'N/A',
                'NA', 'NONE', 'NOT REPORTED',
                'UNSPECIFIED'
            ) then null

            else upper(trim(active_ingredient))
        end as ingredient

    from {{ ref('int_FAERS__drug') }}

),

-- Prevent duplicate drug keys from multiplying therapy records
drug_keys as (

    select
        primary_id,
        quarter,
        drug_sequence_number,

        case
            when count(distinct ingredient) = 1
                then min(ingredient)
            else null
        end as ingredient

    from drugs

    group by
        primary_id,
        quarter,
        drug_sequence_number

),

-- All reported medications: denominator for coverage
drug_summary as (

    select
        primary_id,
        quarter,

        count(*) as total_drug_sequences,

        count(distinct ingredient)
            as distinct_ingredient_count,

        countif(ingredient is null)
            as unknown_ingredient_count

    from drug_keys

    group by primary_id, quarter

),

therapy as (

    select
        primary_id,
        quarter,
        drug_sequence_number,

        safe_cast(start_date as date)
            as start_date,

        safe_cast(end_date as date)
            as end_date,

        treatment_duration

    from {{ ref('int_FAERS__ther') }}

),

-- Join therapy records with active ingredients
therapy_drugs as (

    select
        t.*,
        d.ingredient,

        d.primary_id is not null
            as is_matched_drug,

        case
            when t.start_date is not null
                and t.end_date is not null
                and t.end_date >= t.start_date
            then true
            else false
        end as is_valid_period

    from therapy t

    left join drug_keys d

        on t.primary_id = d.primary_id
        and t.quarter = d.quarter
        and t.drug_sequence_number = d.drug_sequence_number

),

-- Report-level therapy data quality
therapy_summary as (

    select
        primary_id,
        quarter,

        count(*) as therapy_record_count,

        count(distinct if(
            is_matched_drug,
            drug_sequence_number,
            null
        )) as drugs_with_therapy_count,

        countif(
            start_date is null
            or end_date is null
        ) as incomplete_period_count,

        countif(end_date < start_date)
            as invalid_period_count,

        countif(not is_matched_drug)
            as unmatched_therapy_count,

        countif(ingredient is null)
            as unknown_therapy_ingredient_count,

        count(distinct if(
            is_valid_period
                and ingredient is not null,
            drug_sequence_number,
            null
        )) as drugs_with_valid_period_count

    from therapy_drugs

    group by primary_id, quarter

),

-- Remove duplicate valid therapy intervals
valid_periods as (

    select distinct
        primary_id,
        quarter,
        ingredient,
        start_date,
        end_date

    from therapy_drugs

    where is_valid_period
        and ingredient is not null

),

-- Find previous maximum end date
ordered_periods as (

    select
        *,

        max(end_date) over (

            partition by
                primary_id,
                quarter,
                ingredient

            order by start_date, end_date

            rows between unbounded preceding
                and 1 preceding

        ) as previous_max_end_date

    from valid_periods

),

-- Identify separate therapy periods
period_boundaries as (

    select
        *,

        case
            when previous_max_end_date is null
                then 1

            when date_diff(
                start_date,
                previous_max_end_date,
                day
            ) > 1
                then 1

            else 0
        end as new_period

    from ordered_periods

),

-- Assign a period identifier
period_groups as (

    select
        *,

        sum(new_period) over (

            partition by
                primary_id,
                quarter,
                ingredient

            order by start_date, end_date

            rows between unbounded preceding
                and current row

        ) as period_id

    from period_boundaries

),

-- Merge overlapping and adjacent intervals
merged_periods as (

    select
        primary_id,
        quarter,
        ingredient,
        period_id,

        min(start_date) as period_start,
        max(end_date) as period_end,

        date_diff(
            max(end_date),
            min(start_date),
            day
        ) + 1 as duration_days

    from period_groups

    group by
        primary_id,
        quarter,
        ingredient,
        period_id

),

-- Therapy features per active ingredient
ingredient_features as (

    select
        primary_id,
        quarter,
        ingredient,

        count(*) as therapy_period_count,

        avg(duration_days)
            as avg_duration_days,

        max(duration_days)
            as max_duration_days,

        sum(duration_days)
            as total_duration_days

    from merged_periods

    group by
        primary_id,
        quarter,
        ingredient

),

-- Aggregate ingredient features to report level
period_features as (

    select
        primary_id,
        quarter,

        count(*) as ingredients_with_valid_periods,

        sum(therapy_period_count)
            as valid_therapy_period_count,

        countif(therapy_period_count > 1)
            as repeated_ingredient_count,

        max(therapy_period_count)
            as max_periods_per_ingredient,

        safe_divide(
            sum(total_duration_days),
            sum(therapy_period_count)
        ) as avg_therapy_duration_days,

        max(max_duration_days)
            as max_therapy_duration_days

    from ingredient_features

    group by primary_id, quarter

),

-- Include reports without therapy records
report_keys as (

    select primary_id, quarter
    from drug_summary

    union distinct

    select primary_id, quarter
    from therapy_summary

),

report_features as (

    select
        r.primary_id,
        r.quarter,

        coalesce(d.total_drug_sequences, 0)
            as total_drug_sequences,

        coalesce(d.distinct_ingredient_count, 0)
            as distinct_ingredient_count,

        coalesce(d.unknown_ingredient_count, 0)
            as unknown_ingredient_count,

        coalesce(t.therapy_record_count, 0)
            as therapy_record_count,

        coalesce(t.drugs_with_therapy_count, 0)
            as drugs_with_therapy_count,

        coalesce(t.drugs_with_valid_period_count, 0)
            as drugs_with_valid_period_count,

        coalesce(t.incomplete_period_count, 0)
            as incomplete_period_count,

        coalesce(t.invalid_period_count, 0)
            as invalid_period_count,

        coalesce(t.unmatched_therapy_count, 0)
            as unmatched_therapy_count,

        coalesce(t.unknown_therapy_ingredient_count, 0)
            as unknown_therapy_ingredient_count,

        coalesce(p.ingredients_with_valid_periods, 0)
            as ingredients_with_valid_periods,

        coalesce(p.valid_therapy_period_count, 0)
            as valid_therapy_period_count,

        coalesce(p.repeated_ingredient_count, 0)
            as repeated_ingredient_count,

        coalesce(p.max_periods_per_ingredient, 0)
            as max_periods_per_ingredient,

        p.avg_therapy_duration_days,
        p.max_therapy_duration_days,

        safe_divide(
            coalesce(t.drugs_with_valid_period_count, 0),
            d.total_drug_sequences
        ) as therapy_data_coverage

    from report_keys r

    left join drug_summary d
        using (primary_id, quarter)

    left join therapy_summary t
        using (primary_id, quarter)

    left join period_features p
        using (primary_id, quarter)

),

coverage_features as (

    select
        *,

        case
            when therapy_record_count = 0
                then 'No therapy records'

            when valid_therapy_period_count = 0
                then 'No valid periods'

            when therapy_data_coverage = 1
                and unknown_ingredient_count = 0
                and incomplete_period_count = 0
                and invalid_period_count = 0
                and unmatched_therapy_count = 0
                and unknown_therapy_ingredient_count = 0
                then 'Complete'

            else 'Partial'

        end as therapy_coverage_status

    from report_features

)

select
    *,

    case
        when repeated_ingredient_count > 0
            then true

        when therapy_coverage_status = 'Complete'
            then false

        else null

    end as has_repeated_exposure,

    case
        when therapy_coverage_status != 'Complete'
            then 'Unknown'

        when valid_therapy_period_count = 1
            then '1'

        when valid_therapy_period_count between 2 and 4
            then '2-4'

        when valid_therapy_period_count between 5 and 9
            then '5-9'

        else '10+'

    end as therapy_count_group,

    case
        when therapy_coverage_status != 'Complete'
            then 5

        when valid_therapy_period_count = 1
            then 1

        when valid_therapy_period_count between 2 and 4
            then 2

        when valid_therapy_period_count between 5 and 9
            then 3

        else 4

    end as therapy_count_group_order,

    case
        when therapy_coverage_status != 'Complete'
            then 'Unknown'

        when distinct_ingredient_count = 1
            and repeated_ingredient_count = 0
            then 'Single Drug - Single Period'

        when distinct_ingredient_count = 1
            and repeated_ingredient_count > 0
            then 'Single Drug - Repeated Periods'

        when distinct_ingredient_count > 1
            and repeated_ingredient_count = 0
            then 'Multiple Drugs - Single Periods'

        when distinct_ingredient_count > 1
            and repeated_ingredient_count > 0
            then 'Multiple Drugs - Repeated Periods'

        else 'Unknown'

    end as exposure_pattern

from coverage_features