
{{ config(materialized='table') }}

with indications as (

    select
        case_id,
        covid_period,
        indication_category,
        indication_category_group
    from {{ ref('int_temporal__indications') }}

),

period_totals as (

    select
        covid_period,
        count(distinct case_id) as total_cases
    from indications
    group by covid_period

),

category_totals as (

    select
        covid_period,
        indication_category,
        indication_category_group,
        count(distinct case_id) as indication_cases
    from indications
    group by
        covid_period,
        indication_category,
        indication_category_group

),

period_metrics as (

    select
        c.covid_period,
        c.indication_category,
        c.indication_category_group,
        c.indication_cases,
        p.total_cases,

        safe_divide(
            c.indication_cases,
            p.total_cases
        ) * 100 as indication_share

    from category_totals c
    inner join period_totals p
        on c.covid_period = p.covid_period

),

baseline as (

    select
        indication_category,
        indication_category_group,
        indication_share as baseline_indication_share
    from period_metrics
    where covid_period = 'Pre-COVID'

),

final as (

    select
        p.*,
        b.baseline_indication_share,

        p.indication_share
            - b.baseline_indication_share
            as indication_deviation_pp,

        case p.covid_period
            when 'Pre-COVID' then 1
            when 'COVID' then 2
            when 'Transition' then 3
            when 'Post-COVID' then 4
        end as period_sort_order

    from period_metrics p
    left join baseline b
        on p.indication_category = b.indication_category
        and p.indication_category_group = b.indication_category_group

)

select *
from final
