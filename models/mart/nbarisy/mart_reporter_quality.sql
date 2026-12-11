{{ config(materialized='table') }}

-- Mart 2/4: bildirimci tipi ve veri doluluk skoru.
-- Grain: 1 satır / (reporter_type, region_group, is_serious).
-- Doluluk skoru vaka başına 0-3: yaş (0-120), cinsiyet (F/M), kilo (20-300 kg); int_reporter_quality ile aynı kurallar.
-- Kilo bayrağı intermediate view'larda tüm vakalar için olmadığından stg_FAERS__demo'dan hesaplanır.

with weight as (

    select
        primary_id,
        quarter,
        case
            when weight_unit = 'KG'  then reporter_weight
            when weight_unit = 'LBS' then reporter_weight * 0.45359237
        end as weight_kg
    from {{ ref('stg_FAERS__demo') }}

),

-- Son versiyon satırını tek bir (primary_id, quarter) olarak seçmek için.
quarters as (

    select primary_id, quarter
    from {{ ref('int_fetus_neonate') }}

),

case_level as (

    select
        r.primary_id,
        r.reporter_type,
        coalesce(g.region_group, 'Unknown') as region_group,
        v.is_death or v.is_life_threatening or v.is_hospitalization or v.is_disability as is_serious,
        r.age_group not in ('Unknown', 'Outlier') as has_age,
        v.sex_group in ('F', 'M') as has_sex,
        coalesce(w.weight_kg between 20 and 300, false) as has_weight
    from {{ ref('int_reporter_quality') }} as r
    inner join {{ ref('int_case_versions') }} as v
        on r.primary_id = v.primary_id
    left join {{ ref('int_case_geography') }} as g
        on r.primary_id = g.primary_id
    left join quarters as q
        on r.primary_id = q.primary_id
    left join weight as w
        on q.primary_id = w.primary_id
       and q.quarter = w.quarter

)

select
    reporter_type,
    region_group,
    is_serious,
    count(distinct primary_id) as case_count,
    countif(has_age) as age_filled_case_count,
    countif(has_sex) as sex_filled_case_count,
    countif(has_weight) as weight_filled_case_count,
    countif(has_age and has_sex and has_weight) as complete_case_count,
    sum(cast(has_age as int64) + cast(has_sex as int64) + cast(has_weight as int64)) as sum_completeness_score,
    avg(cast(has_age as int64) + cast(has_sex as int64) + cast(has_weight as int64)) as avg_completeness_score
from case_level
group by 1, 2, 3
