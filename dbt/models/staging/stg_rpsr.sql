WITH parsed AS (
  {{ faers_parse('RPSR', ['primaryid','caseid','rpsr_cod']) }}
)
SELECT
  quarter,
  SAFE_CAST(primaryid AS INT64) AS primaryid,
  SAFE_CAST(caseid AS INT64)    AS caseid,
  rpsr_cod
FROM parsed
