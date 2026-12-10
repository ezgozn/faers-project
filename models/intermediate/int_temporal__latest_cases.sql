with demo as (

    select *
    from {{ ref('int_FAERS__demo') }}

),

latest_cases as (

    select *
    from demo

    qualify row_number() over (
        partition by case_id
        order by safe_cast(case_version as int64) desc,
                 quarter desc,
                 primary_id desc
    ) = 1

)

select *
from latest_cases