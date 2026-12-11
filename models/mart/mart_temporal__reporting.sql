
{{ config(materialized='table') }}

with cases as (

    select
        covid_period,
        report_year,
        is_covid_related
    from {{ ref('int_temporal__covid_cases') }}

),

period_metrics as (

    select
        covid_period,
        count(distinct report_year) as period_years,
        count(*) as total_cases,

        safe_divide(
            count(*),
            count(distinct report_year)
        ) as avg_annual_cases,

        countif(is_covid_related) as covid_related_cases,

        safe_divide(
            countif(is_covid_related),
            count(*)
        ) * 100 as covid_related_share

    from cases
    group by covid_period

),

baseline as (

    select
        avg_annual_cases as baseline_annual_cases,
        covid_related_share as baseline_covid_share
    from period_metrics
    where covid_period = 'Pre-COVID'

),

final as (

    select
        p.*,
        b.baseline_annual_cases,
        b.baseline_covid_share,

        safe_divide(
            p.avg_annual_cases - b.baseline_annual_cases,
            b.baseline_annual_cases
        ) * 100 as annual_cases_deviation_pct,

        p.covid_related_share
            - b.baseline_covid_share
            as covid_share_deviation_pp,

        case p.covid_period
            when 'Pre-COVID' then 1
            when 'COVID' then 2
            when 'Transition' then 3
            when 'Post-COVID' then 4
        end as period_sort_order

    from period_metrics p
    cross join baseline b

)

select *
from final
