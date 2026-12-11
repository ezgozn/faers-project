with indications as (

    select
        case_id,
        primary_id,
        quarter,
        report_year,
        covid_period,
        indication_category

    from {{ ref('int_temporal__indications') }}

    where indication_category_group = 'Medical event'

),

reactions as (

    select
        primary_id,
        quarter,
        reaction_category

    from {{ ref('int_temporal__reactions') }}

    where reaction_category_group = 'Medical event'

),

indication_totals as (

    select
        report_year,
        covid_period,
        indication_category,

        count(distinct case_id)
            as indication_cases

    from indications

    group by
        report_year,
        covid_period,
        indication_category

),

category_pairs as (

    select
        i.report_year,
        i.covid_period,
        i.indication_category,
        r.reaction_category,

        count(distinct i.case_id)
            as reaction_cases

    from indications i

    inner join reactions r
        on i.primary_id = r.primary_id
        and i.quarter = r.quarter

    group by
        i.report_year,
        i.covid_period,
        i.indication_category,
        r.reaction_category

)

select
    p.report_year,
    p.covid_period,
    p.indication_category,
    p.reaction_category,

    t.indication_cases,
    p.reaction_cases,

    round(
        safe_divide(
            p.reaction_cases,
            t.indication_cases
        ) * 100, 2
    ) as adverse_event_report_share

from category_pairs p

inner join indication_totals t
    on p.report_year = t.report_year
    and p.covid_period = t.covid_period
    and p.indication_category = t.indication_category

order by
    p.report_year,
    p.indication_category,
    p.reaction_cases desc