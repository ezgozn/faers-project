{{ config(
    materialized = 'view'
) }}

with indi as (

    select * from {{ ref('int_FAERS__indi') }}

),

mapping as (

    select term, category, category_group
    from {{ ref('stg_FAERS__pt_category_mapping') }}

),

dim as (

    select * from {{ ref('category_dim') }}

)

select
    i.*,
    coalesce(m.category, 'Other')        as indication_category,
    d.category_tr                        as indication_category_tr,
    coalesce(m.category_group, 'Other')  as indication_category_group,
    d.category_family                    as indication_category_family,
    d.sort_order                         as indication_category_sort

from indi as i
left join mapping as m
    on i.indi_pt = m.term
left join dim as d
    on d.category = coalesce(m.category, 'Other')