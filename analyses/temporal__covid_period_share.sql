with covid_cases as (

    select
        case_id,
        covid_period,
        is_covid_related

    from {{ ref('int_temporal__covid_cases') }}

),

period_counts as (

    select
        covid_period,
        count(*) as total_cases,
        countif(is_covid_related) as covid_related_cases

    from covid_cases
    group by covid_period

)

select
    covid_period,
    total_cases,
    covid_related_cases,

    total_cases - covid_related_cases
        as no_identified_covid_cases,

    safe_divide(
        covid_related_cases,
        total_cases
    ) * 100 as covid_related_share

from period_counts

order by
    case covid_period
        when 'Pre-COVID' then 1
        when 'COVID' then 2
        when 'Transition' then 3
        when 'Post-COVID' then 4
    end