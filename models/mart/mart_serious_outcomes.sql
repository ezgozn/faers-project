{{ config(materialized='table') }}

with latest_cases as (

    select *
    from {{ ref('int_cases_latest') }}

),

outcomes as (

    select *
    from {{ ref('int_report_outcome_features') }}

),

drugs as (

    select *
    from {{ ref('int_report_drug_features') }}

),

therapy as (

    select *
    from {{ ref('int_report_therapy_features') }}

),

drug_history as (

    select *
    from {{ ref('int_case_drug_history') }}

),

outcome_history as (

    select *
    from {{ ref('int_case_outcome_history') }}

),

clinical_flags as (

    select
        primary_id,

        logical_or(has_covid_mention)
            as has_covid_mention

    from {{ ref('int_report_clinical_categories') }}

    group by primary_id

)

select

    -- =====================================
    -- 1. CASE & PATIENT FEATURES
    -- =====================================

    c.*,

    case
        when c.age_years >= 65 then '65+'
        when c.age_years >= 18
            and c.age_years < 65 then '18-64'
        when c.age_years >= 0
            and c.age_years < 18 then '0-17'
        else 'Unknown'
    end as adult_age_group,


    -- =====================================
    -- 2. SERIOUS OUTCOME FEATURES
    -- =====================================

    coalesce(o.outcome_count, 0)
        as outcome_count,

    coalesce(
        o.outcome_combination,
        'NO SERIOUS OUTCOME CODE'
    ) as outcome_combination,

    coalesce(
        o.outcome_count_group,
        'No Serious Outcome Code'
    ) as outcome_count_group,

    coalesce(o.has_documented_serious_outcome, false)
        as has_serious_outcome_code,

    coalesce(o.has_death, false)
        as has_death,

    coalesce(o.has_hospitalization, false)
        as has_hospitalization,

    coalesce(o.has_life_threatening, false)
        as has_life_threatening,

    coalesce(o.has_disability, false)
        as has_disability,

    coalesce(o.has_congenital_anomaly, false)
        as has_congenital_anomaly,

    coalesce(o.has_required_intervention, false)
        as has_required_intervention,

    coalesce(o.has_other_serious, false)
        as has_other_serious,

    coalesce(o.has_multiple_outcomes, false)
        as has_multiple_outcomes,

    coalesce(o.has_other_serious_only, false)
        as has_other_serious_only,

    coalesce(o.has_de_or_lt, false)
        as has_de_or_lt,

    coalesce(o.has_de_and_ho, false)
        as has_de_and_ho,

    coalesce(o.has_de_or_ho, false)
        as has_de_or_ho,

    coalesce(o.has_de_and_lt, false)
        as has_de_and_lt,

    coalesce(o.has_ho_or_lt, false)
        as has_ho_or_lt,

    coalesce(o.has_de_without_lt, false)
        as has_de_without_lt,

    coalesce(o.has_lt_without_de, false)
        as has_lt_without_de,

    case
        when o.primary_id is null
            then 'Cases without Serious Outcome Codes'

        else 'Cases with Serious Outcome Codes'

    end as serious_outcome_status,


    -- =====================================
    -- 3. MEDICATION FEATURES
    -- =====================================

    d.primary_id is not null
        as has_drug_data,

    d.drug_count,

    d.distinct_drug_count,

    d.primary_suspect_count,

    d.concomitant_drug_count,

    coalesce(d.drug_count_group, 'Unknown')
        as drug_count_group,

    coalesce(d.drug_count_group_order, 5)
        as drug_count_group_order,

    d.has_multiple_drugs,

    d.has_five_plus_drugs,


    -- =====================================
    -- 4. ADMINISTRATION ROUTE
    -- =====================================

    d.distinct_route_count,

    d.has_multiple_routes,

    coalesce(d.has_known_route, false)
        as has_known_route,

    case
        when d.primary_id is null then 'Unknown'
        when d.distinct_route_count = 0 then 'Unknown'
        when d.distinct_route_count = 1 then 'Single Route'
        else 'Multiple Routes'
    end as route_count_group,


    -- =====================================
    -- 5. THERAPY FEATURES
    -- =====================================

    t.primary_id is not null
        as has_therapy_features,

    coalesce(t.therapy_record_count, 0)
        as therapy_record_count,

    t.total_drug_sequences,

    t.distinct_ingredient_count,

    t.unknown_ingredient_count,

    t.drugs_with_therapy_count,

    t.drugs_with_valid_period_count,

    t.ingredients_with_valid_periods,

    t.valid_therapy_period_count,

    t.repeated_ingredient_count,

    t.max_periods_per_ingredient,

    t.avg_therapy_duration_days,

    t.max_therapy_duration_days,

    t.therapy_data_coverage,

    coalesce(
        t.therapy_coverage_status,
        'Unknown'
    ) as therapy_coverage_status,

    coalesce(
        t.therapy_coverage_status = 'Complete',
        false
    ) as has_complete_therapy_data,

    t.has_repeated_exposure,

    coalesce(t.therapy_count_group, 'Unknown')
        as therapy_count_group,

    coalesce(t.therapy_count_group_order, 5)
        as therapy_count_group_order,

    coalesce(t.exposure_pattern, 'Unknown')
        as exposure_pattern,

    case t.exposure_pattern

        when 'Single Drug - Single Period'
            then 1

        when 'Single Drug - Repeated Periods'
            then 2

        when 'Multiple Drugs - Single Periods'
            then 3

        when 'Multiple Drugs - Repeated Periods'
            then 4

        else 5

    end as exposure_pattern_order,


    -- =====================================
    -- 6. CASE FOLLOW-UP & DRUG HISTORY
    -- =====================================

    dh.report_count,

    dh.report_count > 1
        as has_followup,

    dh.first_primary_id,

    dh.latest_primary_id,

    dh.first_drug_count,

    dh.latest_drug_count,

    dh.historical_distinct_drug_count,

    dh.added_drug_count,

    dh.removed_drug_count,

    dh.has_drug_profile_changed,

    dh.drug_profile_change_type,

    dh.latest_drug_count - dh.first_drug_count
        as net_drug_count_change,


    -- =====================================
    -- 7. OUTCOME HISTORY
    -- =====================================

    oh.first_outcome_count,

    oh.latest_outcome_count,

    oh.historical_outcome_count,

    replace(
        oh.first_outcome_combination,
        'NO DOCUMENTED OUTCOME',
        'NO SERIOUS OUTCOME CODE'
    ) as first_outcome_combination,

    replace(
        oh.latest_outcome_combination,
        'NO DOCUMENTED OUTCOME',
        'NO SERIOUS OUTCOME CODE'
    ) as latest_outcome_combination,

    oh.added_outcome_count,

    oh.removed_outcome_count,

    oh.has_outcome_profile_changed,

    case oh.outcome_change_type

        when 'Newly documented'
            then 'Outcome codes added'

        when 'No longer documented'
            then 'Outcome codes no longer reported'

        else oh.outcome_change_type

    end as outcome_change_type,

    oh.latest_outcome_count - oh.first_outcome_count
        as net_outcome_count_change,

    oh.first_has_lt,

    oh.first_has_death,

    oh.latest_has_lt,

    oh.latest_has_death,

    oh.lt_to_de_transition,


    -- =====================================
    -- 8. CASE EVOLUTION ELIGIBILITY
    -- =====================================

    case
        when dh.report_count > 1
            and oh.report_count > 1
            and dh.has_drug_profile_changed is not null
            and oh.has_outcome_profile_changed is not null
        then true
        else false
    end as is_case_evolution_eligible,


    -- =====================================
    -- 9. COVID-19 MENTION
    -- =====================================

    cf.has_covid_mention,

    case
        when cf.primary_id is null
            then 'Unknown'

        when cf.has_covid_mention
            then 'COVID-19 Mentioned'

        else 'No COVID-19 Mention'

    end as covid_mention_status


from latest_cases c

left join outcomes o
    using (primary_id)

left join drugs d
    using (primary_id)

left join therapy t
    using (primary_id, quarter)

left join drug_history dh
    using (case_id)

left join outcome_history oh
    using (case_id)

left join clinical_flags cf
    using (primary_id)