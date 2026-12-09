-- Q06: Şüpheli ilaçlarda (PS/SS) uygulama yolu × karmaşık/yapılandırılmamış doz durumuna göre
--      age_group × weight_band kırılımında vaka sayısı ve HO / LT / DE oranları (%).
--
-- Notlar:
--   * Vaka tekilleştirme ve ham age + age_unit dönüşümü q01 ile; kilo (KG/LBS -> kg) ve bantlar q03 ile aynı.
--   * stg_FAERS__outc primary_id bazında tekilleştirilir (MAX(CASE WHEN ...)).
--   * Uygulama yolu (administration_route) -> route_group:
--       'Parenteral (IV/SC/IM)'  : INTRAVENOUS*, SUBCUTANEOUS*, INTRAMUSCULAR, PARENTERAL
--       'Oral'                   : ORAL*
--       'Unknown'                : NULL / UNKNOWN
--       'Topikal/Inhalasyon/Diğer': geri kalan her şey
--   * is_complex_dose = 1 (ilaç satırı düzeyinde):
--       (a) sayısal doz (dose_amount) boş ama serbest metin doz (verbatim_dose_text) dolu, veya
--       (b) serbest metin / dose_frequency titrasyon, PRN, değişken, haftalık-aylık doz kalıpları içeriyor.
--   * Vaka düzeyi: (primary_id, route_group) için en az bir ilaç satırı karmaşıksa complex_dose_status = 'Complex'.
--     Birden fazla yoldan şüpheli ilacı olan vaka, her yol hücresinde bir kez sayılır (hücreler toplanmamalı).

with demo_case as (

    select
        primary_id,
        case_id,
        quarter,
        age,
        age_unit,
        reporter_weight,
        weight_unit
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
        end as age_in_years,
        case
            when reporter_weight is null
              or weight_unit is null
              or weight_unit not in ('KG', 'LBS') then null
            when weight_unit = 'KG'               then reporter_weight
            else reporter_weight * 0.45359237
        end as weight_kg
    from demo_case

),

demo_seg as (

    select
        primary_id,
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
        end as age_group,
        case
            when weight_kg is null                  then 'Unknown'
            when weight_kg < 20 or weight_kg > 300  then 'Outlier'
            when weight_kg < 50                     then '<50 kg'
            when weight_kg < 65                     then '50-64 kg'
            when weight_kg < 85                     then '65-84 kg'
            else                                         '85+ kg'
        end as weight_band
    from age_std

),

suspect_drug as (

    select
        primary_id,
        case
            when administration_route is null
              or administration_route = 'UNKNOWN'                       then 'Unknown'
            when administration_route like 'INTRAVENOUS%'
              or administration_route like 'SUBCUTANEOUS%'
              or administration_route = 'INTRAMUSCULAR'
              or administration_route = 'PARENTERAL'                    then 'Parenteral (IV/SC/IM)'
            when administration_route like 'ORAL%'                      then 'Oral'
            else                                                             'Topikal/Inhalasyon/Diğer'
        end as route_group,
        case
            when dose_amount is null
             and verbatim_dose_text is not null                         then 1
            when regexp_contains(
                     lower(concat(coalesce(verbatim_dose_text, ''), ' ', coalesce(dose_frequency, ''))),
                     r'titrat|taper|\bprn\b|as needed|as required|variable|varied|varies|adjust|increas|decreas|escalat'
                     r'|weekly|monthly|per week|per month|/week|/month|\bq\s?\d*\s?w(k)?\b|\bqw\b|\bqm\b|every\s+\d*\s*(week|month)'
                 )                                                      then 1
            else 0
        end as is_complex_dose
    from {{ ref('stg_FAERS__drug') }}
    where primary_id is not null
      and drug_role_code in ('PS', 'SS')

),

case_route as (

    select
        primary_id,
        route_group,
        case when max(is_complex_dose) = 1 then 'Complex' else 'Simple/Numeric' end as complex_dose_status
    from suspect_drug
    group by primary_id, route_group

),

outc_case as (

    select
        primary_id,
        max(case when outcome_code = 'DE' then 1 else 0 end) as is_death,
        max(case when outcome_code = 'LT' then 1 else 0 end) as is_life_threatening,
        max(case when outcome_code = 'HO' then 1 else 0 end) as is_hospitalization
    from {{ ref('stg_FAERS__outc') }}
    group by primary_id

),

base as (

    select
        s.age_group,
        s.weight_band,
        r.route_group,
        r.complex_dose_status,
        coalesce(o.is_death, 0)            as is_death,
        coalesce(o.is_life_threatening, 0) as is_life_threatening,
        coalesce(o.is_hospitalization, 0)  as is_hospitalization
    from demo_seg as s
    inner join case_route as r
        on s.primary_id = r.primary_id
    left join outc_case as o
        on s.primary_id = o.primary_id

)

select
    age_group,
    weight_band,
    route_group,
    complex_dose_status,
    count(*)                                                    as cases,
    round(100 * sum(is_hospitalization) / count(*), 2)          as pct_hospitalization,
    round(100 * sum(is_life_threatening) / count(*), 2)         as pct_life_threatening,
    round(100 * sum(is_death) / count(*), 2)                    as pct_death
from base
group by age_group, weight_band, route_group, complex_dose_status
order by age_group, weight_band, route_group, complex_dose_status
