select
    report_year,
    covid_period,

    count(*) as total_cases,
    count(valid_age_years) as valid_age_cases,

    round(
        safe_divide(count(valid_age_years), count(*)) * 100,
        2
    ) as age_completeness_rate,

    round(
        approx_quantiles(valid_age_years, 100)[offset(50)],
        2
    ) as median_patient_age

from {{ ref('int_temporal__demographics') }}

group by report_year, covid_period
order by report_year