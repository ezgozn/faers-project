select
    report_year,
    quarter,
    count(*) as covid_related_cases
from {{ ref('int_temporal__covid_cases') }}
where
    report_year < 2020
    and is_covid_related
group by
    report_year,
    quarter
order by
    report_year,
    quarter