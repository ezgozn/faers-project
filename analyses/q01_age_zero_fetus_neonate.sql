-- Q01: Yaş gruplarına ve 0 yaş alt gruplarına (fetüs/gebelik maruziyeti, yenidoğan/infant)
--      göre vaka sayısı ve ciddiyet oranları (%).
--
-- Notlar:
--   * Birim: vaka (case_id). Her vaka için en yüksek case_version -> en yeni quarter -> en yüksek
--     primary_id satırı tutulur.
--   * Yaş, ham `age` + `age_unit`'ten YENİDEN hesaplanır; stg_FAERS__demo.age_years ROUND(…, 2)
--     kullandığı için 1 günlük bebek bile 0.00 yıl çıkar, ayrım bozulur.
--   * Aykırı: age_in_years < 0 veya > 120. Birimi tanınmayan / yaşı boş kayıtlar '99_unknown'.
--   * age = 0 (ham değer, herhangi bir birimde) -> '00_age_zero'; 0 < yaş < 1 -> '01_under_1y'.
--   * 0 yaş alt grubu, vakanın herhangi bir PT'si kalıba uyuyorsa atanır; öncelik fetüs/gebelik,
--     sonra yenidoğan/infant, kalanlar 'Diğer'.
--   * Ciddiyet: DE (ölüm), LT (yaşamı tehdit), HO (hastane), CA (konjenital anomali);
--     pct_any_serious bu dördünden en az biri. Payda: gruptaki tüm vakalar (OUTC kaydı olmayanlar dahil).

with demo_case as (

    select
        primary_id,
        case_id,
        quarter,
        age,
        age_unit
    from {{ ref('stg_FAERS__demo') }}
    where primary_id is not null
      and case_id is not null
    qualify row_number() over (
        partition by case_id
        order by safe_cast(case_version as int64) desc, quarter desc, primary_id desc
    ) = 1

),

age_std as (

    select
        *,
        case
            when age is null then null
            when age = 0 then 0.0
            when age_unit = 'DEC' then age * 10
            when age_unit = 'YR'  then age
            when age_unit = 'MON' then age / 12
            when age_unit = 'WK'  then age * 7 / 365.25
            when age_unit = 'DY'  then age / 365.25
            when age_unit = 'HR'  then age / 8766
        end as age_in_years
    from demo_case

),

age_seg as (

    select
        primary_id,
        quarter,
        age_in_years,
        age = 0 as is_age_zero,
        case
            when age_in_years is null            then '99_unknown'
            when age_in_years < 0
              or age_in_years > 120              then '98_outlier'
            when age = 0                         then '00_age_zero'
            when age_in_years < 1                then '01_under_1y'
            when age_in_years < 12               then '02_1_11y'
            when age_in_years < 18               then '03_12_17y'
            when age_in_years < 45               then '04_18_44y'
            when age_in_years < 65               then '05_45_64y'
            when age_in_years < 75               then '06_65_74y'
            else                                      '07_75plus'
        end as age_group
    from age_std

),

zero_reac as (

    select
        r.primary_id,
        r.quarter,
        logical_or(regexp_contains(r.pt,
            r'FOETAL|FETAL|FOETUS|FETUS|MATERNAL EXPOSURE|PREGNAN|ABORTION|STILLBIRTH|IN UTERO|PLACENT|GESTATION|TRIMESTER|AMNIOTIC'
        )) as is_fetal,
        logical_or(regexp_contains(r.pt,
            r'NEONAT|NEWBORN|PREMATUR|CONGENITAL|LOW BIRTH WEIGHT|APGAR|INFANT|SMALL FOR DATES'
        )) as is_neonate
    from {{ ref('stg_FAERS__reac') }} as r
    inner join age_seg as a
        on r.primary_id = a.primary_id
       and r.quarter = a.quarter
    where a.is_age_zero
    group by r.primary_id, r.quarter

),

outc_case as (

    -- Vaka (primary_id + quarter) başına tekilleştirilmiş sonuç bayrakları
    select
        primary_id,
        quarter,
        countif(outcome_code = 'DE') > 0 as is_death,
        countif(outcome_code = 'LT') > 0 as is_life_threatening,
        countif(outcome_code = 'HO') > 0 as is_hospitalization,
        countif(outcome_code = 'CA') > 0 as is_congenital_anomaly
    from {{ ref('stg_FAERS__outc') }}
    group by primary_id, quarter

),

base as (

    select
        a.age_group,
        a.is_age_zero,
        case
            when not a.is_age_zero            then null
            when z.is_fetal                   then 'Fetüs / Gebelik Maruziyeti'
            when z.is_neonate                 then 'Yenidoğan / İnfant'
            else                                   'Diğer (age=0, eşleşmeyen PT)'
        end as age_zero_subgroup,
        coalesce(o.is_death, false)             as is_death,
        coalesce(o.is_life_threatening, false)  as is_life_threatening,
        coalesce(o.is_hospitalization, false)   as is_hospitalization,
        coalesce(o.is_congenital_anomaly, false) as is_congenital_anomaly
    from age_seg as a
    left join zero_reac as z
        on a.primary_id = z.primary_id and a.quarter = z.quarter
    left join outc_case as o
        on a.primary_id = o.primary_id and a.quarter = o.quarter

),

segments as (

    select 'age_group' as level, age_group as segment, * except (age_group, age_zero_subgroup, is_age_zero)
    from base

    union all

    select 'age_zero_subgroup', age_zero_subgroup, * except (age_group, age_zero_subgroup, is_age_zero)
    from base
    where is_age_zero

)

select
    level,
    segment,
    count(*)                                                        as cases,
    countif(is_death)                                               as death_cases,
    countif(is_life_threatening)                                    as life_threatening_cases,
    countif(is_hospitalization)                                     as hospitalization_cases,
    countif(is_congenital_anomaly)                                  as congenital_anomaly_cases,
    round(100 * countif(is_death) / count(*), 2)                    as pct_death,
    round(100 * countif(is_life_threatening) / count(*), 2)         as pct_life_threatening,
    round(100 * countif(is_hospitalization) / count(*), 2)          as pct_hospitalization,
    round(100 * countif(is_congenital_anomaly) / count(*), 2)       as pct_congenital_anomaly,
    round(100 * countif(is_death or is_life_threatening or is_hospitalization or is_congenital_anomaly)
          / count(*), 2)                                            as pct_any_serious
from segments
group by level, segment
order by level, segment
