WITH parsed AS (
  {{ faers_parse('REAC', ['primaryid','caseid','pt','drug_rec_act']) }}
)
SELECT
  quarter,
  SAFE_CAST(primaryid AS INT64) AS primaryid,
  SAFE_CAST(caseid AS INT64)    AS caseid,
  pt,
  drug_rec_act
FROM parsed
