-- Q02: Yaş grubu × cinsiyet kırılımında vaka hacmi, toplam içindeki pay (%) ve ciddiyet oranları (%).
--
-- Notlar:
--   * Vaka tekilleştirme ve yaş dönüşümü q01 ile birebir aynı (case_id başına en yeni sürüm; ham age + age_unit).
--   * Cinsiyet: F, M; diğer her şey (UNK, NS, boş) 'OTHER_UNKNOWN'.
--   * stg_FAERS__outc önce primary_id bazında tekilleştirilir (MAX(CASE WHEN ...)),
--     böylece çoklu outcome satırları vaka sayısını şişirmez.
--   * serious_ho_lt_de = DE, LT veya HO'dan en az biri. Payda: hücredeki tüm vakalar (OUTC'si olmayanlar dahil).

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

),

base as (

    select
        a.age_group,
        a.sex_group,
        coalesce(o.is_death, 0)           as is_death,
        coalesce(o.is_life_threatening, 0) as is_life_threatening,
        coalesce(o.is_hospitalization, 0)  as is_hospitalization
    from age_seg as a
    left join outc_case as o
        on a.primary_id = o.primary_id

)

select
    age_group,
    sex_group,
    count(*)                                                           as cases,
    round(100 * count(*) / sum(count(*)) over (), 2)                   as pct_of_total,
    round(100 * sum(is_hospitalization) / count(*), 2)                 as pct_hospitalization,
    round(100 * sum(is_life_threatening) / count(*), 2)                as pct_life_threatening,
    round(100 * sum(is_death) / count(*), 2)                           as pct_death,
    round(100 * countif(is_death = 1 or is_life_threatening = 1 or is_hospitalization = 1)
          / count(*), 2)                                               as pct_serious_ho_lt_de
from base
group by age_group, sex_group
order by age_group, sex_group
