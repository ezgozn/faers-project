-- Çeyrek başına tekilleştirilmiş rapor sayısı (raporun geldiği FAERS çeyreğine göre).
SELECT
  quarter,
  COUNT(*)                                       AS reports,
  COUNTIF(rept_cod = 'EXP')                      AS expedited_reports,
  COUNTIF(sex = 'F')                             AS female,
  COUNTIF(sex = 'M')                             AS male,
  COUNTIF(sex IS NULL OR sex NOT IN ('F', 'M'))  AS sex_unknown
FROM {{ ref('int_cases') }}
GROUP BY quarter
