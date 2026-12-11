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

        count(distinct case_id)
            as indication_cases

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

        count(distinct i.case_id)
            as reaction_cases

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

    select distinct
        reaction_category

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
        'Adverse Event Report Share'
            as metric_name,

        c.indication_category
            as metric_category,

        c.reaction_category
            as metric_subcategory,

        c.covid_period,

        coalesce(p.reaction_cases, 0)
            as numerator,

        c.indication_cases
            as denominator,

        safe_divide(
            coalesce(p.reaction_cases, 0),
            c.indication_cases
        ) * 100 as metric_value,

        '%' as metric_unit,

        'Percentage Point' as deviation_type

    from complete_combinations c

    left join category_pairs p
        on c.covid_period = p.covid_period
        and c.indication_category = p.indication_category
        and c.reaction_category = p.reaction_category

)

select *
from period_metrics

order by
    case covid_period
        when 'Pre-COVID' then 1
        when 'COVID' then 2
        when 'Transition' then 3
        when 'Post-COVID' then 4
    end,
    metric_category,
    metric_value desc