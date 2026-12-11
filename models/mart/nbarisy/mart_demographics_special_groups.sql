{{ config(materialized='table') }}

-- Mart 1/4: demografi, fetüs/yenidoğan ve 65+ polifarmasi.
-- Grain: 1 satır / (age_group, sex, fetus_neonate_category, weight_band, polypharmacy_band, is_serious, is_death).
-- polypharmacy_band tüm yaşlar için int_drug_signals'tan gelir; weight_band yalnızca 65-120 yaşta doludur.

with case_level as (

    select
        v.primary_id,
        coalesce(a.age_group, 'Unknown') as age_group,
        coalesce(a.sex_group, 'OTHER_UNKNOWN') as sex,
        coalesce(f.age_zero_subgroup, 'Not age=0') as fetus_neonate_category,
        coalesce(e.weight_band, 'Not 65+') as weight_band,
        coalesce(s.polypharmacy_band, 'No drug record') as polypharmacy_band,
        v.is_death or v.is_life_threatening or v.is_hospitalization or v.is_disability as is_serious,
        v.is_death,
        coalesce(s.n_total_drugs, 0) as n_total_drugs,
        coalesce(s.n_suspect_drugs, 0) as n_suspect_drugs
    from {{ ref('int_case_versions') }} as v
    left join {{ ref('int_age_sex') }} as a
        on v.primary_id = a.primary_id
    left join {{ ref('int_fetus_neonate') }} as f
        on v.primary_id = f.primary_id
    left join {{ ref('int_elderly_cases') }} as e
        on v.primary_id = e.primary_id
    left join {{ ref('int_drug_signals') }} as s
        on v.primary_id = s.primary_id

)

select
    age_group,
    sex,
    fetus_neonate_category,
    weight_band,
    polypharmacy_band,
    is_serious,
    is_death,
    count(distinct primary_id) as case_count,
    sum(n_total_drugs) as sum_total_drugs,
    sum(n_suspect_drugs) as sum_suspect_drugs
from case_level
group by 1, 2, 3, 4, 5, 6, 7
