{{ config(materialized='view') }}

with mapping as (

    select
        upper(trim(term)) as normalized_term,
        category,
        category_group

    from {{ ref('stg_FAERS__pt_category_mapping') }}

),

reaction_terms as (

    select distinct
        primary_id,
        'Reaction' as category_type,
        upper(trim(pt)) as normalized_term

    from {{ ref('int_FAERS__reac') }}

),

indication_terms as (

    select distinct
        primary_id,
        'Indication' as category_type,
        upper(trim(indi_pt)) as normalized_term

    from {{ ref('int_FAERS__indi') }}

),

all_terms as (

    select * from reaction_terms

    union all

    select * from indication_terms

),

mapped_terms as (

    select
        t.primary_id,
        t.category_type,

        coalesce(m.category, 'Unmapped')
            as category,

        coalesce(m.category_group, 'Other')
            as category_group

    from all_terms t

    left join mapping m
        on t.normalized_term = m.normalized_term

),

report_categories as (

    select distinct
        primary_id,
        category_type,
        category,
        category_group

    from mapped_terms

)

select
    primary_id,
    category_type,
    category,
    category_group,

    logical_or(category = 'COVID-19')
        over (partition by primary_id)
        as has_covid_mention

from report_categories