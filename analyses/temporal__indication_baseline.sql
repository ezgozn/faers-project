with indications as (

    select
        case_id,
        covid_period,
        indication_category

    from {{ ref('int_temporal__indications') }}

),

period_totals as (

    select
        covid_period,
        count(distinct case_id) as total_cases

    from indications
    group by covid_period

),

category_counts as (

    select
        covid_period,
        indication_category,
        count(distinct case_id) as indication_cases

    from indications
    group by
        covid_period,
        indication_category

),

period_metrics as (

    select
        c.covid_period,
        c.indication_category,
        c.indication_cases,
        p.total_cases,

        safe_divide(
            c.indication_cases,
            p.total_cases
        ) * 100 as indication_share

    from category_counts c

    inner join period_totals p
        on c.covid_period = p.covid_period

),

baseline as (

    select
        indication_category,
        indication_share as baseline_indication_share

    from period_metrics

    where covid_period = 'Pre-COVID'

)

select
    p.*,

    b.baseline_indication_share,

    p.indication_share - b.baseline_indication_share
        as indication_deviation_pp

from period_metrics p

left join baseline b
    on p.indication_category = b.indication_category

order by
    case p.covid_period
        when 'Pre-COVID' then 1
        when 'COVID' then 2
        when 'Transition' then 3
        when 'Post-COVID' then 4
    end,
    p.indication_category