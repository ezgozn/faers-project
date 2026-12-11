with period_metrics as (

    select
        covid_period,

        count(*) as total_cases,

        count(distinct report_year) as period_years,

        safe_divide(
            count(*),
            count(distinct report_year)
        ) as avg_annual_cases,

        countif(is_covid_related) as covid_related_cases,

        safe_divide(
            countif(is_covid_related),
            count(*)
        ) * 100 as covid_related_share

    from {{ ref('int_temporal__covid_cases') }}

    group by covid_period

),

baseline as (

    select
        avg_annual_cases as baseline_annual_cases,
        covid_related_share as baseline_covid_share

    from period_metrics

    where covid_period = 'Pre-COVID'

)

select
    p.*,

    b.baseline_annual_cases,

    safe_divide(
        p.avg_annual_cases - b.baseline_annual_cases,
        b.baseline_annual_cases
    ) * 100 as annual_cases_deviation_pct,

    b.baseline_covid_share,

    p.covid_related_share - b.baseline_covid_share
        as covid_share_deviation_pp

from period_metrics p

cross join baseline b

order by
    case p.covid_period
        when 'Pre-COVID' then 1
        when 'COVID' then 2
        when 'Transition' then 3
        when 'Post-COVID' then 4
    end