-- models/ml/ml_FAERS__serious_features.sql
-- One row per CASE.
-- Features: first version of the case (known at first report).
-- Label: is_serious = DE / LT / HO in ANY version of the case (final outcome after follow-ups).
-- Train/test: random 80/20 split by case (not a time-series model).
-- Builds into your dev schema as dbt_ykaloglu_ml.ml_FAERS__serious_features
--
-- CHECK BEFORE RUNNING (adjust names to your staging models):
--   stg_FAERS__demo : primary_id, caseid, age, age_unit, sex, reporter_occupation_code, reporter_country, initial_fda_receipt_date
--   stg_FAERS__outc : primary_id, outc_cod
--   stg_FAERS__drug : primary_id, drug_sequence_number, drug_role_code, administration_route
--   stg_FAERS__indi : primary_id, drug_sequence_number, indi_pt
--   your_pt_category_map : pt, category   (your 25-category MedDRA PT mapping)

{{ config(materialized='table', schema='ml') }}

with demo_all as (
  select * from {{ ref('stg_FAERS__demo') }}
),

demo_first as (
  -- FEATURES come from the FIRST version of each case: what was known when it was first reported
  select *
  from demo_all
  qualify row_number() over (partition by case_id order by initial_fda_receipt_date asc, primary_id asc) = 1
),

demo as (
  select
    primary_id,
    case_id,
    -- age to years, whatever unit it was reported in
    case age_unit
      when 'YR'  then safe_cast(age as float64)
      when 'DEC' then safe_cast(age as float64) * 10
      when 'MON' then safe_cast(age as float64) / 12
      when 'WK'  then safe_cast(age as float64) / 52
      when 'DY'  then safe_cast(age as float64) / 365
      when 'HR'  then safe_cast(age as float64) / 8760
    end as age_years,
    case when sex in ('F', 'M') then sex else 'UNK' end                as sex,
    coalesce(nullif(trim(reporter_occupation_code), ''), 'UNK')                        as reporter_type,
    case when reporter_country is null or trim(reporter_country) = '' then 'Unknown'
         when reporter_country = 'US' then 'US'
         else 'Non-US' end                                              as region,
    extract(year from initial_fda_receipt_date) as report_year      -- year of the FIRST report
    -- if initial_fda_receipt_date is a string like '20230115': safe_cast(substr(initial_fda_receipt_date, 1, 4) as int64)
  from demo_first
),

outc as (
  -- LABEL comes from ALL versions of the case: the final outcome, including follow-ups
  select d.case_id,
         max(case when o.outcome_code in ('DE', 'LT', 'HO') then 1 else 0 end) as is_serious
  from {{ ref('stg_FAERS__outc') }} o
  join demo_all d on d.primary_id = o.primary_id
  group by 1
),

drug_all as (
  -- every drug on the report (suspect + concomitant)
  select primary_id, count(distinct drug_sequence_number) as drug_count
  from {{ ref('stg_FAERS__drug') }}
  group by 1
),

drug_ps as (
  -- the primary suspect drug: its administration_route and its drug_sequence_number (to find its indication)
  select primary_id,
         any_value(coalesce(nullif(trim(administration_route), ''), 'Unknown')) as main_route,
         min(drug_sequence_number) as ps_drug_seq
  from {{ ref('stg_FAERS__drug') }}
  where drug_role_code = 'PS'
  group by 1
),

indi_ps as (
  -- indication category of the primary suspect drug
  select i.primary_id,
         any_value(m.category) as indication_category
  from {{ ref('stg_FAERS__indi') }} i
  join drug_ps p
    on p.primary_id = i.primary_id
   and safe_cast(p.ps_drug_seq as int64) = safe_cast(i.drug_seq as int64)
  left join {{ ref('stg_FAERS__pt_category_mapping') }} m
    on upper(i.indi_pt) = upper(m.term)
  where upper(i.indi_pt) not in ('PRODUCT USED FOR UNKNOWN INDICATION', 'DRUG USE FOR UNKNOWN INDICATION')
  group by 1
)

select
  d.primary_id,
  d.report_year,
  case when d.age_years is null or d.age_years < 0 or d.age_years > 120 then 'Unknown'
       when d.age_years < 18 then '0-17'
       when d.age_years < 65 then '18-64'
       else '65+' end                                  as age_group,
  d.sex,
  d.reporter_type,
  d.region,
  coalesce(a.drug_count, 0)                            as drug_count,
  coalesce(p.main_route, 'Unknown')                    as main_route,
  coalesce(i.indication_category, 'Unknown')          as indication_category,
  coalesce(o.is_serious, 0)                            as is_serious,
  mod(abs(farm_fingerprint(cast(d.case_id as string))), 5) = 0 as is_eval   -- random 20% of cases = test set
from demo d
left join outc     o on o.case_id = d.case_id
left join drug_all a using (primary_id)
left join drug_ps  p using (primary_id)
left join indi_ps  i using (primary_id)
where d.report_year between 2018 and 2024   -- 2025 first reports left out: too little time for follow-ups