-- Q08: Vaka versiyonu, takip süresi ve v1 -> son versiyon sonuç tırmanışı (age_group × sex_group).
--
-- Notlar:
--   * Son versiyon tekilleştirme, ham age + age_unit dönüşümü, cinsiyet gruplaması ve
--     primary_id bazlı outc bayrakları (MAX(CASE WHEN ...)) q01/q02 ile aynı. DS (sakatlık) bayrağı eklendi.
--   * Takip süresi: DATE_DIFF(report_sent_date, initial_fda_receipt_date, DAY); negatif veya eksik tarihler dışarıda.
--   * level = 'version_and_followup':
--       case_version bandı (1, 2, 3-4, 5+, unknown) × age_group × sex_group; vaka sayısı,
--       takip günü medyanı (APPROX_QUANTILES) / ortalaması, DE % ve DS %.
--   * level = 'v1_to_latest_escalation':
--       case_id'de hem case_version = 1 hem de son versiyon > 1 olan vakalar. v1 satırı (aynı versiyon birden çok
--       satırsa en yeni quarter / primary_id) ile son versiyon satırının outc bayrakları karşılaştırılır.
--         v1_ho_to_final_de_pct       : v1'de HO olanlar içinde son versiyonda DE olanların %'si
--         v1_non_fatal_to_final_de_pct: v1'de DE olmayanlar içinde son versiyonda DE olanların %'si
--         v1_to_final_ds_pct          : v1'de DS olmayanlar içinde son versiyonda DS olanların %'si
--       Her oranın paydası ayrıca *_base sütunlarında verilir. age_group/sex_group son versiyon satırından alınır.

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

final_base as (

    select
        f.*,
        coalesce(o.is_death, 0)           as is_death,
        coalesce(o.is_life_threatening, 0) as is_life_threatening,
        coalesce(o.is_hospitalization, 0)  as is_hospitalization,
        coalesce(o.is_disability, 0)       as is_disability
    from final_seg as f
    left join outc_case as o
        on f.primary_id = o.primary_id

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

),

escalation_base as (

    select
        f.age_group,
        f.sex_group,
        coalesce(o1.is_death, 0)           as v1_death,
        coalesce(o1.is_hospitalization, 0) as v1_ho,
        coalesce(o1.is_disability, 0)      as v1_ds,
        f.is_death                         as final_death,
        f.is_disability                    as final_ds
    from final_base as f
    inner join v1_row as v
        on f.case_id = v.case_id
    left join outc_case as o1
        on v.primary_id = o1.primary_id
    where f.case_version_num > 1

),

version_level as (

    select
        'version_and_followup'                                        as level,
        age_group,
        sex_group,
        version_band,
        count(*)                                                      as cases,
        approx_quantiles(followup_days, 100)[offset(50)]              as median_followup_days,
        round(avg(followup_days), 1)                                  as avg_followup_days,
        round(100 * sum(is_death) / count(*), 2)                      as pct_death,
        round(100 * sum(is_disability) / count(*), 2)                 as pct_disability,
        cast(null as int64)                                           as v1_ho_base,
        cast(null as float64)                                         as v1_ho_to_final_de_pct,
        cast(null as int64)                                           as v1_non_fatal_base,
        cast(null as float64)                                         as v1_non_fatal_to_final_de_pct,
        cast(null as int64)                                           as v1_non_ds_base,
        cast(null as float64)                                         as v1_to_final_ds_pct
    from final_base
    group by age_group, sex_group, version_band

),

escalation_level as (

    select
        'v1_to_latest_escalation'                                     as level,
        age_group,
        sex_group,
        cast(null as string)                                          as version_band,
        count(*)                                                      as cases,
        cast(null as int64)                                           as median_followup_days,
        cast(null as float64)                                         as avg_followup_days,
        cast(null as float64)                                         as pct_death,
        cast(null as float64)                                         as pct_disability,
        countif(v1_ho = 1)                                            as v1_ho_base,
        round(100 * safe_divide(countif(v1_ho = 1 and final_death = 1), countif(v1_ho = 1)), 2)
                                                                      as v1_ho_to_final_de_pct,
        countif(v1_death = 0)                                         as v1_non_fatal_base,
        round(100 * safe_divide(countif(v1_death = 0 and final_death = 1), countif(v1_death = 0)), 2)
                                                                      as v1_non_fatal_to_final_de_pct,
        countif(v1_ds = 0)                                            as v1_non_ds_base,
        round(100 * safe_divide(countif(v1_ds = 0 and final_ds = 1), countif(v1_ds = 0)), 2)
                                                                      as v1_to_final_ds_pct
    from escalation_base
    group by age_group, sex_group

)

select * from version_level
union all
select * from escalation_level
order by level, age_group, sex_group, version_band
