with indications as (

    select
        case_id,
        report_year,
        covid_period,
        indication_category,
        indication_category_group

    from {{ ref('int_temporal__indications') }}

),

yearly_totals as (

    select
        report_year,

        count(distinct case_id) as total_cases,

        count(distinct case
            when indication_category not in (
                'Unknown indication',
                'No indication',
                'Missing indication',
                'Unmapped indication'
            )
            then case_id
        end) as known_indication_cases

    from indications

    group by report_year

),

category_totals as (

    select
        report_year,
        covid_period,
        indication_category,
        indication_category_group,

        count(distinct case_id) as category_cases

    from indications

    group by
        report_year,
        covid_period,
        indication_category,
        indication_category_group

)

select
    c.*,
    y.total_cases,
    y.known_indication_cases,

    round(
        safe_divide(
            c.category_cases,
            y.total_cases
        ) * 100,
        2
    ) as total_case_share,

    case
        when c.indication_category not in (
            'Unknown indication',
            'No indication',
            'Missing indication',
            'Unmapped indication'
        )
        then round(
            safe_divide(
                c.category_cases,
                y.known_indication_cases
            ) * 100,
            2
        )
    end as known_indication_share

from category_totals c

inner join yearly_totals y
    on c.report_year = y.report_year

order by
    c.report_year,
    c.category_cases desc