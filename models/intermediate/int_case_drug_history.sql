{{ config(materialized='view') }}

with demo as (

    select distinct
        case_id,
        primary_id,
        quarter,
        safe_cast(case_version as int64) as case_version

    from {{ ref('int_FAERS__demo') }}

),

drug_terms as (

    select distinct
        primary_id,

        case
            when upper(trim(drug_name)) in (
                '', 'UNKNOWN', 'N/A', 'NONE',
                'UNK', 'NA', 'NOT REPORTED',
                'UNSPECIFIED'
            ) then null

            else upper(trim(drug_name))
        end as drug_name

    from {{ ref('int_FAERS__drug') }}

),

report_drugs as (

    select
        primary_id,

        array_agg(
            distinct drug_name
            ignore nulls
            order by drug_name
        ) as drug_set

    from drug_terms

    group by primary_id

),

reports as (

    select
        d.*,

        coalesce(
            r.drug_set,
            array<string>[]
        ) as drug_set

    from demo d

    left join report_drugs r
        using (primary_id)

),

case_history as (

    select
        case_id,

        count(distinct primary_id) as report_count,

        array_agg(
            struct(primary_id, drug_set)

            order by
                case_version asc,
                quarter asc,
                safe_cast(primary_id as int64) asc

            limit 1
        )[offset(0)] as first_report,

        array_agg(
            struct(primary_id, drug_set)

            order by
                case_version desc,
                quarter desc,
                safe_cast(primary_id as int64) desc

            limit 1
        )[offset(0)] as latest_report

    from reports

    group by case_id

),

historical_drugs as (

    select
        d.case_id,

        count(distinct t.drug_name)
            as historical_distinct_drug_count

    from demo d

    left join drug_terms t
        using (primary_id)

    group by d.case_id

),

changes as (

    select
        h.case_id,
        h.report_count,

        h.first_report.primary_id
            as first_primary_id,

        h.latest_report.primary_id
            as latest_primary_id,

        array_length(h.first_report.drug_set)
            as first_drug_count,

        array_length(h.latest_report.drug_set)
            as latest_drug_count,

        d.historical_distinct_drug_count,

        array(

            select drug
            from unnest(h.latest_report.drug_set) as drug

            except distinct

            select drug
            from unnest(h.first_report.drug_set) as drug

        ) as added_drugs,

        array(

            select drug
            from unnest(h.first_report.drug_set) as drug

            except distinct

            select drug
            from unnest(h.latest_report.drug_set) as drug

        ) as removed_drugs

    from case_history h

    left join historical_drugs d
        using (case_id)

),

features as (

    select
        *,

        array_length(added_drugs)
            as added_drug_count,

        array_length(removed_drugs)
            as removed_drug_count

    from changes

)

select
    *,

    case
        when report_count < 2 then null

        when first_drug_count = 0
            or latest_drug_count = 0 then null

        else added_drug_count > 0
            or removed_drug_count > 0

    end as has_drug_profile_changed,

    case
        when report_count < 2
            then 'No follow-up'

        when first_drug_count = 0
            or latest_drug_count = 0
            then 'Unknown'

        when added_drug_count = 0
            and removed_drug_count = 0
            then 'Unchanged'

        when added_drug_count > 0
            and removed_drug_count = 0
            then 'Added only'

        when added_drug_count = 0
            and removed_drug_count > 0
            then 'Removed only'

        else 'Added and removed'

    end as drug_profile_change_type

from features