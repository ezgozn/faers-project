{{ config(materialized='table') }}

-- Mart 4/4: yan etki ortaya çıkış süresi ve çok versiyonlu ciddiyet artışı.
-- Grain: 1 satır / (age_group, sex, version_status, escalation_status, onset_day_band).
-- Ciddiyet artışı: v1'de olmayan ölüm, hastaneye yatış veya sakatlık bayrağının son versiyonda olması.
-- (int_case_versions'ta v1 hayati tehlike bayrağı yoktur. is_escalation_case yalnızca v1 ile karşılaştırılabilir
-- olduğunu gösterir.)
-- p25/median/p75_onset_days satır grain'indedir; satırlar arasında toplanamaz veya ortalanamaz.
-- age_group_* yüzdelikleri yalnızca yaş grubuna göre hesaplanır ve o grubun tüm satırlarında tekrarlanır
-- (Tableau'da MIN veya AVG; SUM değil).

with case_level as (

    select
        v.primary_id,
        coalesce(a.age_group, 'Unknown') as age_group,
        coalesce(a.sex_group, 'OTHER_UNKNOWN') as sex,
        case
            when v.case_version_num is null then 'Unknown'
            when v.case_version_num > 1     then 'Multi-version'
            else                                 'Single version'
        end as version_status,
        case
            when not v.is_escalation_case then 'Not comparable'
            when (v.is_death and not v.v1_death)
              or (v.is_hospitalization and not v.v1_hospitalization)
              or (v.is_disability and not v.v1_disability) then 'Escalated'
            else 'Not escalated'
        end as escalation_status,
        o.time_to_onset_days,
        case
            when o.time_to_onset_days is null then 'No valid onset'
            when o.time_to_onset_days = 0     then '0 days'
            when o.time_to_onset_days <= 7    then '1-7 days'
            when o.time_to_onset_days <= 30   then '8-30 days'
            when o.time_to_onset_days <= 90   then '31-90 days'
            when o.time_to_onset_days <= 365  then '91-365 days'
            else                                   '366+ days'
        end as onset_day_band
    from {{ ref('int_case_versions') }} as v
    left join {{ ref('int_onset_days') }} as o
        on v.primary_id = o.primary_id
    left join {{ ref('int_age_sex') }} as a
        on v.primary_id = a.primary_id

),

agg as (

    select
        age_group,
        sex,
        version_status,
        escalation_status,
        onset_day_band,
        count(distinct primary_id) as case_count,
        count(time_to_onset_days) as valid_onset_case_count,
        approx_quantiles(time_to_onset_days, 4) as onset_quartiles,
        countif(version_status = 'Multi-version') as multi_version_case_count,
        countif(escalation_status = 'Escalated') as escalated_case_count
    from case_level
    group by 1, 2, 3, 4, 5

),

age_group_onset as (

    -- APPROX_QUANTILES NULL değerleri yok sayar: yalnızca geçerli onset günü olan vakalar.
    select
        age_group,
        approx_quantiles(time_to_onset_days, 4) as onset_quartiles
    from case_level
    where time_to_onset_days is not null
    group by age_group

)

select
    age_group,
    sex,
    version_status,
    escalation_status,
    onset_day_band,
    case_count,
    valid_onset_case_count,
    agg.onset_quartiles[safe_offset(1)] as p25_onset_days,
    agg.onset_quartiles[safe_offset(2)] as median_onset_days,
    agg.onset_quartiles[safe_offset(3)] as p75_onset_days,
    multi_version_case_count,
    escalated_case_count,
    g.onset_quartiles[safe_offset(1)] as age_group_p25_onset_days,
    g.onset_quartiles[safe_offset(2)] as age_group_median_onset_days,
    g.onset_quartiles[safe_offset(3)] as age_group_p75_onset_days
from agg
left join age_group_onset as g
    using (age_group)
