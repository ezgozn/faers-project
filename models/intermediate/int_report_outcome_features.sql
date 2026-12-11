{{ config(materialized='view') }}

with aggregated as (

    select
        primary_id,

        count(distinct outcome_code)
            as outcome_count,

        countif(outcome_code = 'DE') > 0
            as has_death,

        countif(outcome_code = 'HO') > 0
            as has_hospitalization,

        countif(outcome_code = 'LT') > 0
            as has_life_threatening,

        countif(outcome_code = 'DS') > 0
            as has_disability,

        countif(outcome_code = 'CA') > 0
            as has_congenital_anomaly,

        countif(outcome_code = 'RI') > 0
            as has_required_intervention,

        countif(outcome_code = 'OT') > 0
            as has_other_serious,

        string_agg(
            distinct outcome_code,
            ' + '
            order by outcome_code
        ) as outcome_combination

    from {{ ref('int_FAERS__outc') }}

    where outcome_code in (
        'DE', 'HO', 'LT', 'DS',
        'CA', 'RI', 'OT'
    )

    group by primary_id

)

select
    *,

    outcome_count > 0
        as has_documented_serious_outcome,

    outcome_count > 1
        as has_multiple_outcomes,

    has_other_serious and outcome_count = 1
        as has_other_serious_only,

    has_death or has_life_threatening
        as has_de_or_lt,

    has_death and has_hospitalization
        as has_de_and_ho,

    -- NEW: Age hypothesis
    has_death or has_hospitalization
        as has_de_or_ho,

    -- NEW: Death & Life-Threatening co-occurrence
    has_death and has_life_threatening
        as has_de_and_lt,

    has_hospitalization or has_life_threatening
        as has_ho_or_lt,

    has_death and not has_life_threatening
        as has_de_without_lt,

    has_life_threatening and not has_death
        as has_lt_without_de,

    case
        when outcome_count = 1 then '1 Outcome'
        when outcome_count = 2 then '2 Outcomes'
        when outcome_count = 3 then '3 Outcomes'
        else '4+ Outcomes'
    end as outcome_count_group

from aggregated