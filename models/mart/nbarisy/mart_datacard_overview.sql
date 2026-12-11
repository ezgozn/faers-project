{{ config(materialized='table') }}

-- Genel sunum KPI tablosu.
-- Grain: 1 satır / (quarter, reporter_type). Her vaka (primary_id) tek satıra düşer; sayım kolonları toplanabilir.
-- median_age ve avg_drugs_per_case toplanamaz; ortalama için sum_total_drugs / case_count kullanılır.
-- overall_median_age tüm vakaların medyanıdır ve her satırda aynıdır (Tableau'da MIN veya AVG; SUM değil).
-- is_serious = ölüm, hayati tehlike, hastaneye yatış veya sakatlık (int_case_versions bayrakları).

with demo as (

    select
        primary_id,
        quarter,
        case
            when age = 0 then 0.0
            when age_unit = 'DEC' then age * 10
            when age_unit = 'YR'  then age
            when age_unit = 'MON' then age / 12
            when age_unit = 'WK'  then age * 7 / 365.25
            when age_unit = 'DY'  then age / 365.25
            when age_unit = 'HR'  then age / 8766
        end as age_in_years
    from {{ ref('stg_FAERS__demo') }}

),

quarters as (

    -- quarter yalnızca int_fetus_neonate içinde vaka bazında mevcut.
    select primary_id, quarter
    from {{ ref('int_fetus_neonate') }}

),

case_level as (

    select
        v.primary_id,
        q.quarter,
        coalesce(r.reporter_type, 'NULL/Unknown') as reporter_type,
        a.age_group,
        a.sex_group,
        if(d.age_in_years between 0 and 120, d.age_in_years, null) as age_in_years,
        v.is_death or v.is_life_threatening or v.is_hospitalization or v.is_disability as is_serious,
        v.is_death,
        coalesce(g.is_us_report, false) as is_us_report,
        coalesce(s.n_total_drugs, 0) as n_total_drugs
    from {{ ref('int_case_versions') }} as v
    inner join quarters as q
        on v.primary_id = q.primary_id
    left join demo as d
        on q.primary_id = d.primary_id
       and q.quarter = d.quarter
    left join {{ ref('int_age_sex') }} as a
        on v.primary_id = a.primary_id
    left join {{ ref('int_reporter_quality') }} as r
        on v.primary_id = r.primary_id
    left join {{ ref('int_case_geography') }} as g
        on v.primary_id = g.primary_id
    left join {{ ref('int_drug_signals') }} as s
        on v.primary_id = s.primary_id

),

overall as (

    select approx_quantiles(age_in_years, 2)[safe_offset(1)] as overall_median_age
    from case_level

)

select
    quarter,
    reporter_type,
    count(distinct primary_id) as case_count,
    approx_quantiles(age_in_years, 2)[safe_offset(1)] as median_age,
    countif(age_in_years is not null) as age_known_case_count,
    countif(age_group = '0 (Fetus/Neonate)') as age_fetus_neonate_count,
    countif(age_group = '<1') as age_under_1_count,
    countif(age_group = '1-11') as age_1_11_count,
    countif(age_group = '12-17') as age_12_17_count,
    countif(age_group = '18-44') as age_18_44_count,
    countif(age_group = '45-64') as age_45_64_count,
    countif(age_group = '65-74') as age_65_74_count,
    countif(age_group = '75+') as age_75_plus_count,
    countif(age_group in ('Unknown', 'Outlier')) as age_unknown_outlier_count,
    countif(sex_group = 'F') as female_count,
    countif(sex_group = 'M') as male_count,
    countif(sex_group = 'OTHER_UNKNOWN') as sex_other_unknown_count,
    countif(is_serious) as serious_case_count,
    countif(is_death) as death_case_count,
    countif(is_us_report) as us_report_count,
    sum(n_total_drugs) as sum_total_drugs,
    safe_divide(sum(n_total_drugs), count(distinct primary_id)) as avg_drugs_per_case,
    any_value(overall_median_age) as overall_median_age
from case_level
cross join overall
group by quarter, reporter_type
