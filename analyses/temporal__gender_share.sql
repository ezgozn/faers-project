with gender_distribution as (

    select
        report_year,
        covid_period,
        gender,
        count(*) as total_cases

    from {{ ref('int_temporal__demographics') }}

    group by
        report_year,
        covid_period,
        gender

),

yearly_totals as (

    select
        *,

        sum(total_cases) over (
            partition by report_year
        ) as yearly_total_cases,

        sum(
            case
                when gender != 'Unknown'
                    then total_cases
                else 0
            end
        ) over (
            partition by report_year
        ) as yearly_known_gender_cases

    from gender_distribution

)

select
    report_year,
    covid_period,
    gender,
    total_cases,
    yearly_total_cases,
    yearly_known_gender_cases,

    round(
        safe_divide(total_cases, yearly_total_cases) * 100,
        2
    ) as total_case_share,

    case
        when gender != 'Unknown' then
            round(
                safe_divide(
                    total_cases,
                    yearly_known_gender_cases
                ) * 100,
                2
            )
        else null
    end as known_gender_share

from yearly_totals

order by report_year, gender