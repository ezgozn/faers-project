-- Q05: Yaş grubu × cinsiyet segmentlerinde ilk 10 reaksiyon (pt): en sık ve en ciddi.
--
-- Notlar:
--   * Vaka tekilleştirme, ham age + age_unit dönüşümü ve cinsiyet gruplaması q01/q02 ile aynı.
--   * stg_FAERS__outc primary_id bazında MAX(CASE WHEN ...) ile tekilleştirilir (q02).
--   * stg_FAERS__reac (primary_id, pt) bazında tekilleştirilir; tekrar eden reaksiyon satırları sayımı şişirmez.
--   * ranking_type:
--       top_10_frequent : segment içinde en çok vakada görülen 10 pt (pct_in_segment = pt vakası / segment vakası).
--       top_10_severe   : en az 30 vakası olan pt'ler arasında pct_death (DE %) sonra pct_serious_de_lt_ho (DE/LT/HO %)
--                         en yüksek 10 pt.
--   * Her iki sıralamada da tüm metrikler (pct_death, pct_serious_de_lt_ho) raporlanır.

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
        a.primary_id,
        a.age_group,
        a.sex_group,
        coalesce(o.is_death, 0)            as is_death,
        coalesce(o.is_life_threatening, 0) as is_life_threatening,
        coalesce(o.is_hospitalization, 0)  as is_hospitalization,
        case
            when coalesce(o.is_death, 0) = 1
              or coalesce(o.is_life_threatening, 0) = 1
              or coalesce(o.is_hospitalization, 0) = 1 then 1 else 0
        end as is_serious
    from age_seg as a
    left join outc_case as o
        on a.primary_id = o.primary_id

),

reac_case as (

    select distinct
        primary_id,
        pt
    from {{ ref('stg_FAERS__reac') }}
    where primary_id is not null
      and pt is not null

),

segment_total as (

    select
        age_group,
        sex_group,
        count(*) as segment_cases
    from base
    group by age_group, sex_group

),

pt_stats as (

    select
        b.age_group,
        b.sex_group,
        r.pt,
        count(*)                                                    as cases,
        round(100 * sum(b.is_death) / count(*), 2)                  as pct_death,
        round(100 * sum(b.is_serious) / count(*), 2)                as pct_serious_de_lt_ho
    from base as b
    inner join reac_case as r
        on b.primary_id = r.primary_id
    group by b.age_group, b.sex_group, r.pt

),

pt_seg as (

    select
        p.age_group,
        p.sex_group,
        p.pt,
        p.cases,
        t.segment_cases,
        round(100 * p.cases / t.segment_cases, 2) as pct_in_segment,
        p.pct_death,
        p.pct_serious_de_lt_ho
    from pt_stats as p
    inner join segment_total as t
        on p.age_group = t.age_group
       and p.sex_group = t.sex_group

),

ranked as (

    select
        'top_10_frequent' as ranking_type,
        *,
        row_number() over (
            partition by age_group, sex_group
            order by cases desc, pt
        ) as rank_no
    from pt_seg

    union all

    select
        'top_10_severe' as ranking_type,
        *,
        row_number() over (
            partition by age_group, sex_group
            order by pct_death desc, pct_serious_de_lt_ho desc, cases desc, pt
        ) as rank_no
    from pt_seg
    where cases >= 30

)

select
    ranking_type,
    age_group,
    sex_group,
    rank_no,
    pt,
    cases,
    segment_cases,
    pct_in_segment,
    pct_death,
    pct_serious_de_lt_ho
from ranked
where rank_no <= 10
order by ranking_type, age_group, sex_group, rank_no
