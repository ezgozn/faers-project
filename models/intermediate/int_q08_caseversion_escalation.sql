-- Q08 satır bazlı hali: son versiyon vaka başına versiyon bandı, takip süresi, son versiyon sonuç bayrakları (DE/LT/HO/DS)
-- ve (varsa) ilk versiyon (v1) sonuç bayrakları.
-- Grain: 1 satır / tekilleştirilmiş son versiyon vaka (case_id) -> primary_id
-- is_escalation_case = 1 : case_id'de hem case_version = 1 hem de son versiyon > 1 var (v1_* sütunları dolu).
-- Diğer vakalarda v1_* sütunları NULL.

with demo_all as (

    select
        primary_id,
        case_id,
        quarter,
        safe_cast(case_version as int64) as case_version_num,
        age,
        age_unit,
        sex,
        report_sent_date,
        initial_fda_receipt_date
    from {{ ref('stg_FAERS__demo') }}
    where primary_id is not null
      and case_id is not null

),

demo_case as (

    select *
    from demo_all
    qualify row_number() over (
        partition by case_id
        order by case_version_num desc, quarter desc, primary_id desc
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

final_seg as (

    select
        primary_id,
        case_id,
        case_version_num,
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
        end as age_group,
        case
            when case_version_num is null then 'unknown'
            when case_version_num = 1     then '1'
            when case_version_num = 2     then '2'
            when case_version_num <= 4    then '3-4'
            else                               '5+'
        end as version_band,
        case
            when report_sent_date is not null
             and initial_fda_receipt_date is not null
             and report_sent_date >= initial_fda_receipt_date
            then date_diff(report_sent_date, initial_fda_receipt_date, day)
        end as followup_days
    from age_std

),

outc_case as (

    select
        primary_id,
        max(case when outcome_code = 'DE' then 1 else 0 end) as is_death,
        max(case when outcome_code = 'LT' then 1 else 0 end) as is_life_threatening,
        max(case when outcome_code = 'HO' then 1 else 0 end) as is_hospitalization,
        max(case when outcome_code = 'DS' then 1 else 0 end) as is_disability
    from {{ ref('stg_FAERS__outc') }}
    group by primary_id

),

v1_row as (

    select
        case_id,
        primary_id
    from demo_all
    where case_version_num = 1
    qualify row_number() over (
        partition by case_id
        order by quarter desc, primary_id desc
    ) = 1

)

select
    f.primary_id,
    f.case_id,
    f.case_version_num,
    f.version_band,
    f.age_group,
    f.sex_group,
    f.followup_days,
    coalesce(o.is_death, 0)            as is_death,
    coalesce(o.is_life_threatening, 0) as is_life_threatening,
    coalesce(o.is_hospitalization, 0)  as is_hospitalization,
    coalesce(o.is_disability, 0)       as is_disability,
    (v.case_id is not null and f.case_version_num > 1) as is_escalation_case,
    case when v.case_id is not null and f.case_version_num > 1 then coalesce(o1.is_death, 0)           end as v1_death,
    case when v.case_id is not null and f.case_version_num > 1 then coalesce(o1.is_hospitalization, 0) end as v1_hospitalization,
    case when v.case_id is not null and f.case_version_num > 1 then coalesce(o1.is_disability, 0)      end as v1_disability
from final_seg as f
left join outc_case as o
    on f.primary_id = o.primary_id
left join v1_row as v
    on f.case_id = v.case_id
left join outc_case as o1
    on v.primary_id = o1.primary_id
