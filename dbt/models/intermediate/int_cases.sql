-- Vaka başına tek rapor (FDA önerisi):
--   1) Aynı primaryid birden fazla çeyrekte gelmişse en son çeyrektekini tut.
--   2) Her caseid için en yüksek fda_dt'li sürümü, eşitlikte en yüksek primaryid'yi tut.
--   3) Silinen vaka listelerindeki caseid'leri çıkar.
WITH by_primaryid AS (
  SELECT *
  FROM {{ ref('stg_demo') }}
  WHERE primaryid IS NOT NULL
    AND caseid IS NOT NULL
  QUALIFY ROW_NUMBER() OVER (PARTITION BY primaryid ORDER BY quarter DESC) = 1
),
latest_version AS (
  SELECT *
  FROM by_primaryid
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY caseid
    ORDER BY fda_dt DESC, primaryid DESC
  ) = 1
),
deleted AS (
  SELECT DISTINCT caseid
  FROM {{ ref('stg_deleted_cases') }}
  WHERE caseid IS NOT NULL
)
SELECT l.*
FROM latest_version AS l
LEFT JOIN deleted AS d USING (caseid)
WHERE d.caseid IS NULL
