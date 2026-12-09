-- Q02 satır bazlı hali: son versiyon vaka başına yaş grubu, cinsiyet grubu ve sonuç bayrakları (DE / LT / HO).
-- Grain: 1 satır / tekilleştirilmiş vaka (case_id) -> primary_id

with demo_case as (

    select
        primary_id,
        case_id,
        quarter,
        age,
        age_unit,
        sex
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
        case_id,
        case
            when sex in ('F', 'M') then sex
            else 'OTHER_UNKNOWN'
        end as sex_group,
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
    a.primary_id,
    a.case_id,
    a.age_group,
    a.sex_group,
    coalesce(o.is_death, 0)            as is_death,
    coalesce(o.is_life_threatening, 0) as is_life_threatening,
    coalesce(o.is_hospitalization, 0)  as is_hospitalization
from age_seg as a
left join outc_case as o
    on a.primary_id = o.primary_id
