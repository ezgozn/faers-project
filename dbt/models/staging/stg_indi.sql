WITH parsed AS (
  {{ faers_parse('INDI', ['primaryid','caseid','indi_drug_seq','indi_pt']) }}
)
SELECT
  quarter,
  SAFE_CAST(primaryid AS INT64)     AS primaryid,
  SAFE_CAST(caseid AS INT64)        AS caseid,
  SAFE_CAST(indi_drug_seq AS INT64) AS indi_drug_seq,
  indi_pt
FROM parsed
