-- Q01 satır bazlı hali: son versiyon vaka başına yaş grubu, age=0 alt grubu (fetüs / yenidoğan) ve sonuç bayrakları.
-- Grain: 1 satır / tekilleştirilmiş vaka (case_id) -> (primary_id, quarter)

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
        case_id,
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

    select
        primary_id,
        quarter,
        countif(outcome_code = 'DE') > 0 as is_death,
        countif(outcome_code = 'LT') > 0 as is_life_threatening,
        countif(outcome_code = 'HO') > 0 as is_hospitalization,
        countif(outcome_code = 'CA') > 0 as is_congenital_anomaly
    from {{ ref('stg_FAERS__outc') }}
    group by primary_id, quarter

)

select
    a.primary_id,
    a.case_id,
    a.quarter,
    a.age_group,
    a.is_age_zero,
    case
        when not a.is_age_zero            then null
        when z.is_fetal                   then 'Fetüs / Gebelik Maruziyeti'
        when z.is_neonate                 then 'Yenidoğan / İnfant'
        else                                   'Diğer (age=0, eşleşmeyen PT)'
    end as age_zero_subgroup,
    coalesce(o.is_death, false)              as is_death,
    coalesce(o.is_life_threatening, false)   as is_life_threatening,
    coalesce(o.is_hospitalization, false)    as is_hospitalization,
    coalesce(o.is_congenital_anomaly, false) as is_congenital_anomaly
from age_seg as a
left join zero_reac as z
    on a.primary_id = z.primary_id and a.quarter = z.quarter
left join outc_case as o
    on a.primary_id = o.primary_id and a.quarter = o.quarter
