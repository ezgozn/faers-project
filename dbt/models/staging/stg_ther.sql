WITH parsed AS (
  {{ faers_parse('THER', ['primaryid','caseid','dsg_drug_seq','start_dt','end_dt','dur','dur_cod']) }}
)
SELECT
  quarter,
  SAFE_CAST(primaryid AS INT64)    AS primaryid,
  SAFE_CAST(caseid AS INT64)       AS caseid,
  SAFE_CAST(dsg_drug_seq AS INT64) AS dsg_drug_seq,
  start_dt,
  {{ faers_date('start_dt') }}     AS start_date,
  end_dt,
  {{ faers_date('end_dt') }}       AS end_date,
  SAFE_CAST(dur AS NUMERIC)        AS dur,
  dur_cod
FROM parsed
