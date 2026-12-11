{{ config(materialized = 'table') }}

with indi as (

    select distinct
        primary_id,
        quarter,
        indication_category
    from {{ ref('int_FAERS__indi_categorized') }}

)

select
    indication_category,
    count(distinct primary_id) as report_count
from indi
group by indication_category