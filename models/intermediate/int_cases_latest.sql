{{ config(materialized='view') }}

with latest_cases as (

    select
        case_id,
        primary_id,
        case_version,
        quarter,
        age_years,
        sex

    from {{ ref('int_FAERS__demo') }}

    where case_id is not null

    qualify row_number() over (
        partition by case_id
        order by
            safe_cast(case_version as int64) desc,
            quarter desc,
            primary_id desc
    ) = 1

)

select
    *,

    case
        when age_years is null or age_years < 0
            then 'Unknown'
        when age_years < 18 then '0-17'
        when age_years < 25 then '18-24'
        when age_years < 45 then '25-44'
        when age_years < 65 then '45-64'
        when age_years < 75 then '65-74'
        else '75+'
    end as age_group,

    case
        when age_years is null or age_years < 0 then 7
        when age_years < 18 then 1
        when age_years < 25 then 2
        when age_years < 45 then 3
        when age_years < 65 then 4
        when age_years < 75 then 5
        else 6
    end as age_group_order,

    case
        when age_years >= 65 then 1
        when age_years >= 18
            and age_years < 65 then 0
        else null
    end as age_65_plus,

    safe_cast(substr(quarter, 1, 4) as int64)
        as quarter_year

from latest_cases