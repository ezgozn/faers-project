-- Q07: Tedavi başlangıcından olaya kadar geçen süre (time_to_onset_days) – yaş grubu ve kırılganlık segmenti.
--
-- Notlar:
--   * Vaka tekilleştirme ve ham age + age_unit dönüşümü q01 ile; kilo (KG/LBS -> kg) ve bantlar q03 ile aynı.
--   * Tarihler: stg_FAERS__demo.adverse_event_date ve stg_FAERS__ther.start_date staging'de zaten DATE tipinde
--     (yalnızca tam YYYYMMDD tarihler dönüştürülmüş, kısmi tarihler NULL). Bu yüzden SAFE.PARSE_DATE gerekmez;
--     NULL olmayan DATE = geçerli tam tarih kabul edilir.
--   * ther, (primary_id, drug_sequence_number) üzerinden yalnızca PS/SS ilaçlarla eşleştirilir.
--   * Vaka başına en erken start_date (MIN) alınır; 0 <= DATE_DIFF(event_date, start_date, DAY) <= 3650 filtrelenir.
--     Filtre vaka düzeyinde en erken başlangıca uygulanır (geçersiz aralıktaki vakalar dışarıda kalır).
--   * stg_FAERS__outc primary_id bazında tekilleştirilir (MAX(CASE WHEN ...)).
--   * level = 'age_group'        : tüm yaş grupları.
--     level = 'frailty_segment'  : yalnızca 65-120 yaş × kilo bandı (q03 bantları).
--   * Oranlar yalnızca geçerli tarihli vakalar üzerinden hesaplanır.

with demo_case as (

    select
        primary_id,
        case_id,
        quarter,
        age,
        age_unit,
        adverse_event_date,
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
        adverse_event_date,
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
            when age_in_years >= 65 and age_in_years <= 120 then 1 else 0
        end as is_geriatric,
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

suspect_start as (

    select
        t.primary_id,
        min(t.start_date) as start_date
    from {{ ref('stg_FAERS__ther') }} as t
    inner join {{ ref('stg_FAERS__drug') }} as d
        on t.primary_id = d.primary_id
       and t.drug_sequence_number = d.drug_sequence_number
    where d.drug_role_code in ('PS', 'SS')
      and t.start_date is not null
    group by t.primary_id

),

onset as (

    select
        s.primary_id,
        s.age_group,
        s.is_geriatric,
        s.weight_band,
        date_diff(s.adverse_event_date, st.start_date, day) as time_to_onset_days
    from demo_seg as s
    inner join suspect_start as st
        on s.primary_id = st.primary_id
    where s.adverse_event_date is not null
      and date_diff(s.adverse_event_date, st.start_date, day) between 0 and 3650

),

outc_case as (

    select
        primary_id,
        max(case when outcome_code = 'DE' then 1 else 0 end) as is_death,
        max(case when outcome_code = 'HO' then 1 else 0 end) as is_hospitalization
    from {{ ref('stg_FAERS__outc') }}
    group by primary_id

),

base as (

    select
        o.age_group,
        o.is_geriatric,
        o.weight_band,
        o.time_to_onset_days,
        coalesce(c.is_death, 0)           as is_death,
        coalesce(c.is_hospitalization, 0) as is_hospitalization
    from onset as o
    left join outc_case as c
        on o.primary_id = c.primary_id

),

segments as (

    select 'age_group' as level, age_group as segment, time_to_onset_days, is_death, is_hospitalization
    from base

    union all

    select 'frailty_segment' as level, concat('65+ | ', weight_band) as segment, time_to_onset_days, is_death, is_hospitalization
    from base
    where is_geriatric = 1

)

select
    level,
    segment,
    count(*)                                                      as cases_valid_dates,
    approx_quantiles(time_to_onset_days, 100)[offset(25)]         as q1_onset_days,
    approx_quantiles(time_to_onset_days, 100)[offset(50)]         as median_onset_days,
    approx_quantiles(time_to_onset_days, 100)[offset(75)]         as q3_onset_days,
    round(100 * sum(is_hospitalization) / count(*), 2)            as pct_hospitalization,
    round(100 * sum(is_death) / count(*), 2)                      as pct_death
from segments
group by level, segment
order by level, segment
