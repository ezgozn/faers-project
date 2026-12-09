WITH parsed AS (
  {{ faers_parse('OUTC', ['primaryid','caseid','outc_cod']) }}
)
SELECT
  quarter,
  SAFE_CAST(primaryid AS INT64) AS primaryid,
  SAFE_CAST(caseid AS INT64)    AS caseid,
  outc_cod
FROM parsed
