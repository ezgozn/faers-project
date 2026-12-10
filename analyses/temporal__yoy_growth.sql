with yearly_cases as (

    select
        report_year,
        covid_period,
        count(*) as total_cases
    from {{ ref('int_temporal__cases') }}
    group by
        report_year,
        covid_period

),

previous_year as (

    select
        *,
        lag(total_cases) over (
            order by report_year
        ) as previous_year_cases
    from yearly_cases

)

select
    *,
    round(
        safe_divide(
            total_cases - previous_year_cases,
            previous_year_cases
        ) * 100,
        2
    ) as yoy_growth_rate

from previous_year
order by report_year