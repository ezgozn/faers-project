
{{ config(materialized='table') }}

with indications as (

    select
        case_id,
        primary_id,
        quarter,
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
        covid_period,
        indication_category,
        count(distinct case_id) as indication_cases
    from indications
    group by
        covid_period,
        indication_category

),

category_pairs as (

    select
        i.covid_period,
        i.indication_category,
        r.reaction_category,
        count(distinct i.case_id) as reaction_cases
    from indications i
    inner join reactions r
        on i.primary_id = r.primary_id
        and i.quarter = r.quarter
    group by
        i.covid_period,
        i.indication_category,
        r.reaction_category

),

reaction_categories as (

    select distinct reaction_category
    from category_pairs

),

complete_combinations as (

    select
        i.covid_period,
        i.indication_category,
        r.reaction_category,
        i.indication_cases
    from indication_totals i
    cross join reaction_categories r

),

period_metrics as (

    select
        c.covid_period,
        c.indication_category,
        c.reaction_category,
        c.indication_cases,

        coalesce(p.reaction_cases, 0) as reaction_cases,

        safe_divide(
            coalesce(p.reaction_cases, 0),
            c.indication_cases
        ) * 100 as reaction_share

    from complete_combinations c
    left join category_pairs p
        on c.covid_period = p.covid_period
        and c.indication_category = p.indication_category
        and c.reaction_category = p.reaction_category

),

baseline as (

    select
        indication_category,
        reaction_category,
        reaction_share as baseline_reaction_share
    from period_metrics
    where covid_period = 'Pre-COVID'

),

final as (

    select
        p.*,
        b.baseline_reaction_share,

        p.reaction_share
            - b.baseline_reaction_share
            as reaction_deviation_pp,

        case p.covid_period
            when 'Pre-COVID' then 1
            when 'COVID' then 2
            when 'Transition' then 3
            when 'Post-COVID' then 4
        end as period_sort_order

    from period_metrics p
    left join baseline b
        on p.indication_category = b.indication_category
        and p.reaction_category = b.reaction_category

)

select *
from final
