-- Q03: Geriatrik (>= 65 yaş) vakalarda kilo bandı ve polifarmasi bandına göre
--      hastaneye yatış (HO) / ölüm (DE) oranları ve referansa göre HO risk çarpanı.
--
-- Notlar:
--   * Vaka tekilleştirme ve yaş dönüşümü q01 ile birebir aynı.
--   * Kilo: ham reporter_weight + weight_unit (KG, LBS). <20 veya >300 kg -> 'Outlier';
--     eksik kilo veya KG/LBS dışı birim -> 'Unknown'.
--   * Polifarmasi: vaka başına tekil ilaç sayısı = COUNT(DISTINCT COALESCE(active_ingredient, drug_name)),
--     böylece marka/jenerik adı farkı aynı etken maddeyi ikiye bölmez. İlaç kaydı olmayanlar 'No drug record'.
--   * stg_FAERS__outc primary_id bazında tekilleştirilir (MAX(CASE WHEN ...)).
--   * İki boyut ayrı değerlendirilir (level = weight_band | polypharmacy_band); her boyutun referansı:
--     '65-84 kg' ve '1' ilaç. hospitalization_risk_ratio = pct_ho / ref_pct_ho (kendi level'ı içinde).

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
        end as age_in_years
    from demo_case

),

geriatric as (

    select
        primary_id,
        case
            when reporter_weight is null
              or weight_unit not in ('KG', 'LBS')
              or weight_unit is null                       then null
            when weight_unit = 'KG'                        then reporter_weight
            else reporter_weight * 0.45359237
        end as weight_kg
    from age_std
    where age_in_years >= 65
      and age_in_years <= 120

),

weight_seg as (

    select
        primary_id,
        case
            when weight_kg is null                  then 'Unknown'
            when weight_kg < 20 or weight_kg > 300  then 'Outlier'
            when weight_kg < 50                     then '<50 kg'
            when weight_kg < 65                     then '50-64 kg'
            when weight_kg < 85                     then '65-84 kg'
            else                                         '85+ kg'
        end as weight_band
    from geriatric

),

drug_cnt as (

    select
        d.primary_id,
        count(distinct coalesce(d.active_ingredient, d.drug_name)) as n_drugs
    from {{ ref('stg_FAERS__drug') }} as d
    inner join geriatric as g
        on d.primary_id = g.primary_id
    group by d.primary_id

),

outc_case as (

    select
        primary_id,
        max(case when outcome_code = 'HO' then 1 else 0 end) as is_hospitalization,
        max(case when outcome_code = 'DE' then 1 else 0 end) as is_death
    from {{ ref('stg_FAERS__outc') }}
    group by primary_id

),

base as (

    select
        w.weight_band,
        case
            when coalesce(c.n_drugs, 0) = 0 then 'No drug record'
            when c.n_drugs = 1              then '1'
            when c.n_drugs <= 4             then '2-4'
            when c.n_drugs <= 9             then '5-9'
            else                                 '10+'
        end as polypharmacy_band,
        coalesce(o.is_hospitalization, 0) as is_hospitalization,
        coalesce(o.is_death, 0)           as is_death
    from weight_seg as w
    left join drug_cnt as c
        on w.primary_id = c.primary_id
    left join outc_case as o
        on w.primary_id = o.primary_id

),

segments as (

    select 'weight_band' as level, weight_band as segment, is_hospitalization, is_death
    from base

    union all

    select 'polypharmacy_band', polypharmacy_band, is_hospitalization, is_death
    from base

),

agg as (

    select
        level,
        segment,
        count(*)                                        as cases,
        round(100 * sum(is_hospitalization) / count(*), 2) as pct_ho,
        round(100 * sum(is_death) / count(*), 2)           as pct_de
    from segments
    group by level, segment

)

select
    level,
    segment,
    cases,
    pct_ho,
    pct_de,
    max(if(segment in ('65-84 kg', '1'), pct_ho, null)) over (partition by level) as ref_pct_ho,
    round(safe_divide(pct_ho,
        max(if(segment in ('65-84 kg', '1'), pct_ho, null)) over (partition by level)), 2) as hospitalization_risk_ratio
from agg
order by level, segment
