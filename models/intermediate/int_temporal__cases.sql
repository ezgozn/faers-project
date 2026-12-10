with latest_cases as (

    select *
    from {{ ref('int_temporal__latest_cases') }}

),

filtered_cases as (

    select *
    from latest_cases
    where initial_fda_receipt_date between
        date '2018-01-01' and date '2025-12-31'

),

enriched_cases as (

    select
        *,

        extract(year from initial_fda_receipt_date)
            as report_year,

        extract(quarter from initial_fda_receipt_date)
            as report_quarter,

        date_trunc(initial_fda_receipt_date, month)
            as report_month,

        case
            when extract(year from initial_fda_receipt_date)
                between 2018 and 2019 then 'Pre-COVID'

            when extract(year from initial_fda_receipt_date)
                between 2020 and 2022 then 'COVID'

            when extract(year from initial_fda_receipt_date)
                = 2023 then 'Transition'

            when extract(year from initial_fda_receipt_date)
                between 2024 and 2025 then 'Post-COVID'

        end as covid_period,

case
    when quarter < '2021Q4' then 'Legacy'
    else 'Modernized'
end as faers_system_period,

case
    when quarter in ('2021Q4', '2022Q1') then true
    else false
end as is_extract_anomaly,

case
    when quarter < '2024Q1' then 'Before Scope Change'
    else 'After Scope Change'
end as faers_scope_period

    from filtered_cases

)

select *
from enriched_cases