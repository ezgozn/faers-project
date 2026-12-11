{{ config(materialized = 'table') }}

with reac as (

    select distinct
        primary_id,
        quarter,
        pt_category,
        pt_category_tr,
        pt_category_family,
        pt_category_group,
        pt_category_sort
    from {{ ref('int_FAERS__reac_categorized') }}

),

flags as (

    select * from {{ ref('int_FAERS__case_drug_flags') }}

)

select
    r.pt_category,
    r.pt_category_tr,
    r.pt_category_family,
    r.pt_category_group,
    r.pt_category_sort,
    count(distinct r.primary_id)                                          as report_count,
    count(distinct case when f.has_co_used_drug then r.primary_id end)     as co_used_report_count,
    count(distinct case when f.has_interacting_drug then r.primary_id end) as interacting_report_count,
    safe_divide(
        count(distinct case when f.has_co_used_drug then r.primary_id end),
        count(distinct r.primary_id)
    )                                                                     as co_used_share
from reac as r
left join flags as f
    on r.primary_id = f.primary_id
   and r.quarter    = f.quarter
group by 1, 2, 3, 4, 5