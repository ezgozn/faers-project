{{ config(materialized = 'table') }}

-- 1 satır = 1 ilaç: en sık olay kategorisi ve en sık kullanım nedeni

with top_event as (

    select
        active_ingredient,
        pt_category  as top_event_category,
        report_count as top_event_report_count
    from {{ ref('mart_FAERS__drug_category') }}
    where pt_category_group = 'Medical event'
      and pt_category <> 'General, administration site and investigations'
    qualify row_number() over (partition by active_ingredient
                               order by report_count desc) = 1

),

top_indication as (

    select
        active_ingredient,
        indication_category as top_indication_category,
        report_count        as top_indication_report_count
    from {{ ref('mart_FAERS__indication_drug') }}
    qualify row_number() over (partition by active_ingredient
                               order by report_count desc) = 1

)

select
    coalesce(e.active_ingredient, i.active_ingredient) as active_ingredient,
    e.top_event_category,
    e.top_event_report_count,
    i.top_indication_category,
    i.top_indication_report_count
from top_event as e
full outer join top_indication as i
    on e.active_ingredient = i.active_ingredient