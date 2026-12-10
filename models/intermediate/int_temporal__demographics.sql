with cases as (

    select
        case_id,
        primary_id,
        quarter,
        report_year,
        report_quarter,
        report_month,
        covid_period,
        age_years,
        age_group,
        sex
    from {{ ref('int_temporal__cases') }}

),

cleaned_demographics as (

    select
        *,

        case
            when age_years between 0 and 120
                then age_years
            else null
        end as valid_age_years,

        case
            when upper(sex) = 'M' then 'Male'
            when upper(sex) = 'F' then 'Female'
            else 'Unknown'
        end as gender

    from cases

),

enriched_demographics as (

    select
        *,

        case
            when valid_age_years is null then 'Unknown'
            when valid_age_years < 18 then '0-17'
            when valid_age_years < 35 then '18-34'
            when valid_age_years < 50 then '35-49'
            when valid_age_years < 65 then '50-64'
            when valid_age_years < 80 then '65-79'
            else '80+'
        end as patient_age_group

    from cleaned_demographics

)

select *
from enriched_demographics