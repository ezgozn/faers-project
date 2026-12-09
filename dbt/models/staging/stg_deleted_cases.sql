-- Silinen vakalar. Çeyreklik dosya adları yıllara göre değişiyor:
--   DELE19Q1.txt · ADR19Q3DeletedCases.txt · 20Q4DeletedCases.txt · DELETE21Q4.txt
-- AllDeletedCases.txt çeyreksiz toplu listedir; quarter = NULL olarak eklenir.
WITH quarterly AS (
  SELECT DISTINCT
    CONCAT('20', UPPER(REGEXP_EXTRACT(_FILE_NAME, r'(?i)/(?:DELETE|DELE|ADR)?(\d{2}Q\d)[^/]*\.txt$'))) AS quarter,
    SAFE_CAST(REGEXP_EXTRACT(line, r'^\s*(\d+)') AS INT64) AS caseid,
    'quarterly' AS source_list
  FROM {{ source('faers_raw', 'ext_lines') }}
  WHERE REGEXP_CONTAINS(_FILE_NAME, r'(?i)/(?:DELETE\d{2}Q\d|DELE\d{2}Q\d|(?:ADR)?\d{2}Q\dDeletedCases)[^/]*\.txt$')
    AND REGEXP_CONTAINS(line, r'^\s*\d')
),
all_deleted AS (
  SELECT DISTINCT
    CAST(NULL AS STRING) AS quarter,
    SAFE_CAST(REGEXP_EXTRACT(line, r'^\s*(\d+)') AS INT64) AS caseid,
    'all_deleted_cases' AS source_list
  FROM {{ source('faers_raw', 'ext_lines') }}
  WHERE REGEXP_CONTAINS(_FILE_NAME, r'(?i)/AllDeletedCases\.txt$')
    AND REGEXP_CONTAINS(line, r'^\s*\d')
)
SELECT * FROM quarterly
UNION ALL
SELECT * FROM all_deleted
