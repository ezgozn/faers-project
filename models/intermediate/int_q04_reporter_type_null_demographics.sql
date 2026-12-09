-- Q04 satır bazlı hali: son versiyon vaka başına yaş grubu, bildirimci tipi, demografik doluluk segmenti ve sonuç bayrakları (DE / LT / HO).
-- Grain: 1 satır / tekilleştirilmiş vaka (case_id) -> primary_id

with demo_case as (

    select
        primary_id,
        case_id,
        quarter,
        age,
        age_unit,
        sex,
        reporter_weight,
        weight_unit,
        reporter_occupation_code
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
              or weight_unit not in ('KG', 'LBS')  then null
            when weight_unit = 'KG'                then reporter_weight
            else reporter_weight * 0.45359237
        end as weight_kg
    from demo_case

),

demo_seg as (

    select
        primary_id,
        case_id,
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
        coalesce(
            if(reporter_occupation_code in ('MD', 'PH', 'OT', 'LW', 'CN'), reporter_occupation_code, null),
            'NULL/Unknown'
        ) as reporter_type,
        (age_in_years between 0 and 120)  as has_age,
        (sex in ('F', 'M'))               as has_sex,
        (weight_kg between 20 and 300)    as has_weight
    from age_std

),

outc_case as (

    select
        primary_id,
        max(case when outcome_code = 'DE' then 1 else 0 end) as is_death,
        max(case when outcome_code = 'LT' then 1 else 0 end) as is_life_threatening,
        max(case when outcome_code = 'HO' then 1 else 0 end) as is_hospitalization
    from {{ ref('stg_FAERS__outc') }}
    group by primary_id

)

select
    d.primary_id,
    d.case_id,
    d.age_group,
    d.reporter_type,
    case
        when cast(coalesce(d.has_age, false) as int64)
           + cast(coalesce(d.has_sex, false) as int64)
           + cast(coalesce(d.has_weight, false) as int64) = 3 then 'Tam (3/3)'
        when cast(coalesce(d.has_age, false) as int64)
           + cast(coalesce(d.has_sex, false) as int64)
           + cast(coalesce(d.has_weight, false) as int64) = 0 then 'Tamamen Eksik (0/3)'
        else 'Kısmi Eksik (1-2/3)'
    end as completeness,
    coalesce(o.is_death, 0)            as is_death,
    coalesce(o.is_life_threatening, 0) as is_life_threatening,
    coalesce(o.is_hospitalization, 0)  as is_hospitalization
from demo_seg as d
left join outc_case as o
    on d.primary_id = o.primary_id
