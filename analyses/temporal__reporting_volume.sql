select
    report_year,
    report_quarter,
    report_month,
    covid_period,
    count(*) as total_cases
from {{ ref('int_temporal__cases') }}
group by
    report_year,
    report_quarter,
    report_month,
    covid_period
order by report_month