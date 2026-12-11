{{ config(materialized='view') }}

with latest_cases as (

    select
        case_id,
        primary_id,
        quarter

    from {{ ref('int_cases_latest') }}

),

clinical_categories as (

    select
        c.case_id,
        c.primary_id,
        c.quarter,
        m.category_type,
        m.category,
        m.category_group

    from latest_cases c

    inner join {{ ref('int_report_clinical_categories') }} m
        using (primary_id)

),

administration_routes as (

    select
        c.case_id,
        c.primary_id,
        c.quarter,

        'Administration Route' as category_type,

        route as category,

        'Administration Route' as category_group

    from latest_cases c

    inner join {{ ref('int_report_drug_features') }} d
        using (primary_id)

    cross join unnest(d.administration_routes) as route

),

unknown_routes as (

    select
        c.case_id,
        c.primary_id,
        c.quarter,

        'Administration Route' as category_type,

        'Unknown' as category,

        'Administration Route' as category_group

    from latest_cases c

    left join {{ ref('int_report_drug_features') }} d
        using (primary_id)

    where not coalesce(d.has_known_route, false)

),

all_categories as (

    select * from clinical_categories

    union all

    select * from administration_routes

    union all

    select * from unknown_routes

),

category_presence as (

    select
        case_id,

        logical_or(category_type = 'Reaction')
            as has_reaction_category,

        logical_or(category_type = 'Indication')
            as has_indication_category

    from clinical_categories

    group by case_id

),

missing_categories as (

    select
        c.case_id,
        c.primary_id,
        c.quarter,

        category_type,

        'No Category Data' as category,

        'Other' as category_group

    from latest_cases c

    left join category_presence p
        using (case_id)

    cross join unnest([
        'Reaction',
        'Indication'
    ]) as category_type

    where
        (
            category_type = 'Reaction'
            and not coalesce(p.has_reaction_category, false)
        )
        or
        (
            category_type = 'Indication'
            and not coalesce(p.has_indication_category, false)
        )

),

combined as (

    select * from all_categories

    union all

    select * from missing_categories

)

select distinct

    case_id,
    primary_id,
    quarter,
    category_type,
    category,
    category_group,

    case
        when category in (
            'Unknown indication',
            'Unknown',
            'No Category Data',
            'Unmapped'
        ) then true
        else false
    end as is_unknown_category,

    case
        when category_group = 'Medical event'
            and category != 'Death'
        then true
        else false
    end as is_clinical_comparison_category

from combined