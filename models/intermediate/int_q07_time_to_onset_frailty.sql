-- Q07 satır bazlı hali: geçerli tarihli vaka başına time_to_onset_days (olay tarihi - en erken PS/SS tedavi başlangıcı),
-- yaş grubu, geriatrik bayrağı, kilo bandı ve sonuç bayrakları (DE / HO).
-- Grain: 1 satır / tekilleştirilmiş vaka (case_id) -> primary_id; yalnızca 0 <= onset <= 3650 gün olanlar.
-- adverse_event_date ve start_date staging'de zaten DATE tipinde (kısmi tarihler NULL).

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
        case_id,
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

outc_case as (

    select
        primary_id,
        max(case when outcome_code = 'DE' then 1 else 0 end) as is_death,
        max(case when outcome_code = 'HO' then 1 else 0 end) as is_hospitalization
    from {{ ref('stg_FAERS__outc') }}
    group by primary_id

)

select
    s.primary_id,
    s.case_id,
    s.age_group,
    s.is_geriatric,
    s.weight_band,
    date_diff(s.adverse_event_date, st.start_date, day) as time_to_onset_days,
    coalesce(c.is_death, 0)           as is_death,
    coalesce(c.is_hospitalization, 0) as is_hospitalization
from demo_seg as s
inner join suspect_start as st
    on s.primary_id = st.primary_id
left join outc_case as c
    on s.primary_id = c.primary_id
where s.adverse_event_date is not null
  and date_diff(s.adverse_event_date, st.start_date, day) between 0 and 3650
