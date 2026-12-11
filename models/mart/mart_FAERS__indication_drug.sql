{{ config(materialized = 'table') }}

with ps as (

    select distinct
        primary_id,
        quarter,
        drug_sequence_number,
        active_ingredient
    from {{ ref('int_FAERS__drug') }}
    where drug_role_code = 'PS'
      and active_ingredient is not null

),

indi as (

    select distinct
        primary_id,
        quarter,
        drug_seq,
        indication_category
    from {{ ref('int_FAERS__indi_categorized') }}
    where indication_category not in ('Unknown indication', 'Other')

)

select
    i.indication_category,
    p.active_ingredient,
    count(distinct p.primary_id) as report_count
from ps as p
join indi as i
    on p.primary_id = i.primary_id
   and p.quarter    = i.quarter
   and p.drug_sequence_number = i.drug_seq       -- endikasyon tam olarak bu ilaç için
group by 1, 2