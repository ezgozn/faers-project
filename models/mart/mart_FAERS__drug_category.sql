{{ config(materialized = 'table') }}

with ps as (

    select distinct
        primary_id,
        quarter,
        active_ingredient
    from {{ ref('int_FAERS__drug') }}
    where drug_role_code = 'PS'
      and active_ingredient is not null

),

reac as (

    select distinct
        primary_id,
        quarter,
        pt_category,
        pt_category_tr,
        pt_category_family,
        pt_category_group
    from {{ ref('int_FAERS__reac_categorized') }}

),

drug_totals as (

    -- ilacın toplam PS rapor sayısı (kategori payını hesaplamak için)
    select active_ingredient, count(distinct primary_id) as drug_report_count
    from ps
    group by 1

)

select
    p.active_ingredient,
    r.pt_category,
    r.pt_category_tr,
    r.pt_category_family,
    r.pt_category_group,
    count(distinct r.primary_id)                                   as report_count,
    t.drug_report_count,
    safe_divide(count(distinct r.primary_id), t.drug_report_count) as share_of_drug_reports
from ps as p
join reac as r
    on p.primary_id = r.primary_id
   and p.quarter    = r.quarter
join drug_totals as t
    on p.active_ingredient = t.active_ingredient
group by 1, 2, 3, 4, 5, 7