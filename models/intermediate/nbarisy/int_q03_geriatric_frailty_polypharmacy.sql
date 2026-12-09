-- Q03 satır bazlı hali: 65-120 yaş vaka başına kilo bandı, tekil ilaç sayısı / polifarmasi bandı ve sonuç bayrakları (HO / DE).
-- Grain: 1 satır / tekilleştirilmiş geriatrik vaka (case_id) -> primary_id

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
        case_id,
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
        case_id,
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

)

select
    w.primary_id,
    w.case_id,
    w.weight_band,
    coalesce(c.n_drugs, 0) as n_drugs,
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
