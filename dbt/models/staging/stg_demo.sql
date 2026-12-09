WITH parsed AS (
  {{ faers_parse('DEMO', [
      'primaryid','caseid','caseversion','i_f_code','event_dt','mfr_dt','init_fda_dt','fda_dt',
      'rept_cod','auth_num','mfr_num','mfr_sndr','lit_ref','age','age_cod','age_grp','sex','e_sub',
      'wt','wt_cod','rept_dt','to_mfr','occp_cod','reporter_country','occr_country'
  ]) }}
)
SELECT
  quarter,
  SAFE_CAST(primaryid AS INT64)   AS primaryid,
  SAFE_CAST(caseid AS INT64)      AS caseid,
  SAFE_CAST(caseversion AS INT64) AS caseversion,
  i_f_code,
  event_dt,
  {{ faers_date('event_dt') }}    AS event_date,
  mfr_dt,
  init_fda_dt,
  {{ faers_date('init_fda_dt') }} AS init_fda_date,
  fda_dt,
  {{ faers_date('fda_dt') }}      AS fda_date,
  rept_cod,
  auth_num,
  mfr_num,
  mfr_sndr,
  lit_ref,
  SAFE_CAST(age AS NUMERIC)       AS age,
  age_cod,
  age_grp,
  sex,
  e_sub,
  SAFE_CAST(wt AS NUMERIC)        AS wt,
  wt_cod,
  rept_dt,
  {{ faers_date('rept_dt') }}     AS rept_date,
  to_mfr,
  occp_cod,
  reporter_country,
  occr_country
FROM parsed
