with cases as (

    select
        case_id,
        primary_id,
        quarter,
        report_year,
        report_quarter,
        report_month,
        covid_period

    from {{ ref('int_temporal__cases') }}

),

reactions as (

    select
        primary_id,
        quarter,
        upper(trim(pt)) as pt

    from {{ ref('int_FAERS__reac') }}

),

mapping as (

    select
        upper(trim(term)) as term,
        category,
        category_group

    from {{ ref('stg_FAERS__pt_category_mapping') }}

),

categorized_reactions as (

    select distinct
        r.primary_id,
        r.quarter,

        case
            when r.pt is null or r.pt = ''
                then 'Missing reaction'

            when m.term is null
                then 'Unmapped reaction'

            else m.category
        end as reaction_category,

        coalesce(m.category_group, 'Other')
            as reaction_category_group

    from reactions r

    left join mapping m
        on r.pt = m.term

),

case_reactions as (

    select
        c.*,

        coalesce(
            r.reaction_category,
            'No reaction'
        ) as reaction_category,

        coalesce(
            r.reaction_category_group,
            'Other'
        ) as reaction_category_group

    from cases c

    left join categorized_reactions r
        on c.primary_id = r.primary_id
        and c.quarter = r.quarter

)

select *
from case_reactions