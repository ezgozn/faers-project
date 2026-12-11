{{ config(
    materialized = 'table',
    cluster_by = ['primary_id']
) }}

with reac as (

    select * from {{ ref('int_FAERS__reac') }}

),

mapping as (

    select term, category, category_group
    from {{ ref('stg_FAERS__pt_category_mapping') }}

),

dim as (

    select * from {{ ref('category_dim') }}

)

select
    r.quarter,
    r.primary_id,
    r.case_id,

    -- pt + kategorileri
    r.pt,
    coalesce(m_pt.category, 'Other')        as pt_category,
    d_pt.category_tr                        as pt_category_tr,
    coalesce(m_pt.category_group, 'Other')  as pt_category_group,
    d_pt.category_family                    as pt_category_family,
    d_pt.sort_order                         as pt_category_sort,

    -- recurrence + kategorileri (kolon boşsa hepsi null)
    r.drug_recurrence_reaction,
    case when r.drug_recurrence_reaction is not null
         then coalesce(m_rec.category, 'Other') end        as recurrence_category,
    d_rec.category_tr                                      as recurrence_category_tr,
    case when r.drug_recurrence_reaction is not null
         then coalesce(m_rec.category_group, 'Other') end  as recurrence_category_group,
    d_rec.category_family                                  as recurrence_category_family,
    d_rec.sort_order                                       as recurrence_category_sort

from reac as r
left join mapping as m_pt
    on r.pt = m_pt.term
left join mapping as m_rec
    on r.drug_recurrence_reaction = m_rec.term
left join dim as d_pt
    on d_pt.category = coalesce(m_pt.category, 'Other')
left join dim as d_rec
    on r.drug_recurrence_reaction is not null
   and d_rec.category = coalesce(m_rec.category, 'Other')