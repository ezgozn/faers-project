WITH parsed AS (
  {{ faers_parse('DRUG', [
      'primaryid','caseid','drug_seq','role_cod','drugname','prod_ai','val_vbm','route','dose_vbm',
      'cum_dose_chr','cum_dose_unit','dechal','rechal','lot_num','exp_dt','nda_num','dose_amt',
      'dose_unit','dose_form','dose_freq'
  ]) }}
)
SELECT
  quarter,
  SAFE_CAST(primaryid AS INT64) AS primaryid,
  SAFE_CAST(caseid AS INT64)    AS caseid,
  SAFE_CAST(drug_seq AS INT64)  AS drug_seq,
  role_cod,
  drugname,
  prod_ai,
  val_vbm,
  route,
  dose_vbm,
  cum_dose_chr,
  cum_dose_unit,
  dechal,
  rechal,
  lot_num,
  exp_dt,
  nda_num,
  dose_amt,
  dose_unit,
  dose_form,
  dose_freq
FROM parsed
