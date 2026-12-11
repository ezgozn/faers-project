{{ config(materialized='view') }}

with outcomes as (

    select distinct
        cases.case_id,
        cases.primary_id,
        cases.quarter,
        outc.outcome_code

    from {{ ref('int_cases_latest') }} as cases

    inner join {{ ref('int_FAERS__outc') }} as outc
        on cases.primary_id = outc.primary_id
        and cases.quarter = outc.quarter

    where outc.outcome_code in (
        'DE', 'HO', 'LT', 'DS',
        'CA', 'RI', 'OT'
    )

)

select
    a.case_id,
    a.primary_id,
    a.quarter,

    a.outcome_code as outcome_1,
    b.outcome_code as outcome_2,

    concat(
        a.outcome_code,
        ' + ',
        b.outcome_code
    ) as outcome_pair

from outcomes as a

inner join outcomes as b
    on a.case_id = b.case_id
    and a.outcome_code < b.outcome_code