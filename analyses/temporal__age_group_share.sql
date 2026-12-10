with age_distribution as (

    select
        report_year,
        covid_period,
        patient_age_group,
        count(*) as total_cases

    from {{ ref('int_temporal__demographics') }}

    group by
        report_year,
        covid_period,
        patient_age_group

),

yearly_totals as (

    select
        *,

        sum(total_cases) over (
            partition by report_year
        ) as yearly_total_cases,

        sum(
            case
                when patient_age_group != 'Unknown'
                    then total_cases
                else 0
            end
        ) over (
            partition by report_year
        ) as yearly_known_age_cases

    from age_distribution

)

select
    report_year,
    covid_period,
    patient_age_group,
    total_cases,
    yearly_total_cases,
    yearly_known_age_cases,

    round(
        safe_divide(total_cases, yearly_total_cases) * 100,
        2
    ) as total_case_share,

    case
        when patient_age_group != 'Unknown' then
            round(
                safe_divide(total_cases, yearly_known_age_cases) * 100,
                2
            )
        else null
    end as known_age_share

from yearly_totals

order by report_year, patient_age_group