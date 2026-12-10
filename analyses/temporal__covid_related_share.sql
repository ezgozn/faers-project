select
    report_year,
    covid_period,

    count(*) as total_cases,
    count(distinct case_id) as unique_cases,

    countif(is_covid_indication) as covid_indication_cases,
    countif(is_covid_reaction) as covid_reaction_cases,
    countif(is_covid_drug) as covid_drug_cases,
    countif(is_covid_related) as covid_related_cases,

    round(
        safe_divide(
            countif(is_covid_related),
            count(*)
        ) * 100,
        2
    ) as covid_related_report_share

from {{ ref('int_temporal__covid_cases') }}

group by
    report_year,
    covid_period

order by report_year