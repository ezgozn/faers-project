-- =====================================================================
-- faers_bigquery.sql  —  FAERS ASCII dosyalarını BigQuery'ye yükler
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1) Veri seti (dataset). Konum bucket'ınla aynı olmalı (EU veya US).
-- ---------------------------------------------------------------------
CREATE SCHEMA IF NOT EXISTS `PROJE_ID.faers`
OPTIONS (location = 'EU');


-- ---------------------------------------------------------------------
-- 2) Harici tablo: bucket'taki bütün .txt dosyalarının satırları
--    Ayraç olarak sekme (\t) veriyoruz: FDA dosyalarında sekme karakteri
--    bulunmaz, böylece BigQuery satırı bölmez; bölme işini aşağıda SQL yapar.
--    ISO_8859_1 kodlaması UTF-8 olmayan baytlarda hata vermez.
-- ---------------------------------------------------------------------
CREATE OR REPLACE EXTERNAL TABLE `PROJE_ID.faers.ext_lines` (
  line STRING
)
OPTIONS (
  format = 'CSV',
  uris = ['gs://BUCKET_ADI/*'],   -- bucket'taki tüm dosyalar (klasör fark etmez)
  field_delimiter = '\t',
  quote = '',
  skip_leading_rows = 0,
  allow_jagged_rows = true,
  max_bad_records = 1000000,
  encoding = 'ISO_8859_1'
);

-- Kontrol: dosya başına satır sayısı (her dosya bir kez görünmeli)
-- SELECT _FILE_NAME, COUNT(*) FROM `PROJE_ID.faers.ext_lines` GROUP BY 1 ORDER BY 1;


-- ---------------------------------------------------------------------
-- 3) Ham tablolar: her tablo için ayrı CREATE TABLE ... AS SELECT
--    quarter      : dosya adındaki '19Q3' -> '2019Q3'
--    başlık satırı: sayıyla başlamadığı için elenir
--    bozuk satır  : parça sayısı tutmuyorsa elenir
-- ---------------------------------------------------------------------
-- DEMO
CREATE OR REPLACE TABLE `PROJE_ID.faers.demo` AS
WITH src AS (
  SELECT
    CONCAT('20', UPPER(REGEXP_EXTRACT(_FILE_NAME, r'(?i)/DEMO(\d{2}Q\d)[^/]*\.txt$'))) AS quarter,
    SPLIT(RTRIM(line, '\r'), '$') AS a
  FROM `PROJE_ID.faers.ext_lines`
  WHERE REGEXP_CONTAINS(_FILE_NAME, r'(?i)/DEMO\d{2}Q\d[^/]*\.txt$')
    AND REGEXP_CONTAINS(line, r'^\d')
)
SELECT
  quarter,
  NULLIF(a[SAFE_OFFSET(0)], '') AS primaryid,
  NULLIF(a[SAFE_OFFSET(1)], '') AS caseid,
  NULLIF(a[SAFE_OFFSET(2)], '') AS caseversion,
  NULLIF(a[SAFE_OFFSET(3)], '') AS i_f_code,
  NULLIF(a[SAFE_OFFSET(4)], '') AS event_dt,
  NULLIF(a[SAFE_OFFSET(5)], '') AS mfr_dt,
  NULLIF(a[SAFE_OFFSET(6)], '') AS init_fda_dt,
  NULLIF(a[SAFE_OFFSET(7)], '') AS fda_dt,
  NULLIF(a[SAFE_OFFSET(8)], '') AS rept_cod,
  NULLIF(a[SAFE_OFFSET(9)], '') AS auth_num,
  NULLIF(a[SAFE_OFFSET(10)], '') AS mfr_num,
  NULLIF(a[SAFE_OFFSET(11)], '') AS mfr_sndr,
  NULLIF(a[SAFE_OFFSET(12)], '') AS lit_ref,
  NULLIF(a[SAFE_OFFSET(13)], '') AS age,
  NULLIF(a[SAFE_OFFSET(14)], '') AS age_cod,
  NULLIF(a[SAFE_OFFSET(15)], '') AS age_grp,
  NULLIF(a[SAFE_OFFSET(16)], '') AS sex,
  NULLIF(a[SAFE_OFFSET(17)], '') AS e_sub,
  NULLIF(a[SAFE_OFFSET(18)], '') AS wt,
  NULLIF(a[SAFE_OFFSET(19)], '') AS wt_cod,
  NULLIF(a[SAFE_OFFSET(20)], '') AS rept_dt,
  NULLIF(a[SAFE_OFFSET(21)], '') AS to_mfr,
  NULLIF(a[SAFE_OFFSET(22)], '') AS occp_cod,
  NULLIF(a[SAFE_OFFSET(23)], '') AS reporter_country,
  NULLIF(a[SAFE_OFFSET(24)], '') AS occr_country
FROM src
WHERE ARRAY_LENGTH(a) = 25
   OR (ARRAY_LENGTH(a) = 26 AND a[OFFSET(25)] = '');

-- DRUG
CREATE OR REPLACE TABLE `PROJE_ID.faers.drug` AS
WITH src AS (
  SELECT
    CONCAT('20', UPPER(REGEXP_EXTRACT(_FILE_NAME, r'(?i)/DRUG(\d{2}Q\d)[^/]*\.txt$'))) AS quarter,
    SPLIT(RTRIM(line, '\r'), '$') AS a
  FROM `PROJE_ID.faers.ext_lines`
  WHERE REGEXP_CONTAINS(_FILE_NAME, r'(?i)/DRUG\d{2}Q\d[^/]*\.txt$')
    AND REGEXP_CONTAINS(line, r'^\d')
)
SELECT
  quarter,
  NULLIF(a[SAFE_OFFSET(0)], '') AS primaryid,
  NULLIF(a[SAFE_OFFSET(1)], '') AS caseid,
  NULLIF(a[SAFE_OFFSET(2)], '') AS drug_seq,
  NULLIF(a[SAFE_OFFSET(3)], '') AS role_cod,
  NULLIF(a[SAFE_OFFSET(4)], '') AS drugname,
  NULLIF(a[SAFE_OFFSET(5)], '') AS prod_ai,
  NULLIF(a[SAFE_OFFSET(6)], '') AS val_vbm,
  NULLIF(a[SAFE_OFFSET(7)], '') AS route,
  NULLIF(a[SAFE_OFFSET(8)], '') AS dose_vbm,
  NULLIF(a[SAFE_OFFSET(9)], '') AS cum_dose_chr,
  NULLIF(a[SAFE_OFFSET(10)], '') AS cum_dose_unit,
  NULLIF(a[SAFE_OFFSET(11)], '') AS dechal,
  NULLIF(a[SAFE_OFFSET(12)], '') AS rechal,
  NULLIF(a[SAFE_OFFSET(13)], '') AS lot_num,
  NULLIF(a[SAFE_OFFSET(14)], '') AS exp_dt,
  NULLIF(a[SAFE_OFFSET(15)], '') AS nda_num,
  NULLIF(a[SAFE_OFFSET(16)], '') AS dose_amt,
  NULLIF(a[SAFE_OFFSET(17)], '') AS dose_unit,
  NULLIF(a[SAFE_OFFSET(18)], '') AS dose_form,
  NULLIF(a[SAFE_OFFSET(19)], '') AS dose_freq
FROM src
WHERE ARRAY_LENGTH(a) = 20
   OR (ARRAY_LENGTH(a) = 21 AND a[OFFSET(20)] = '');

-- REAC
CREATE OR REPLACE TABLE `PROJE_ID.faers.reac` AS
WITH src AS (
  SELECT
    CONCAT('20', UPPER(REGEXP_EXTRACT(_FILE_NAME, r'(?i)/REAC(\d{2}Q\d)[^/]*\.txt$'))) AS quarter,
    SPLIT(RTRIM(line, '\r'), '$') AS a
  FROM `PROJE_ID.faers.ext_lines`
  WHERE REGEXP_CONTAINS(_FILE_NAME, r'(?i)/REAC\d{2}Q\d[^/]*\.txt$')
    AND REGEXP_CONTAINS(line, r'^\d')
)
SELECT
  quarter,
  NULLIF(a[SAFE_OFFSET(0)], '') AS primaryid,
  NULLIF(a[SAFE_OFFSET(1)], '') AS caseid,
  NULLIF(a[SAFE_OFFSET(2)], '') AS pt,
  NULLIF(a[SAFE_OFFSET(3)], '') AS drug_rec_act
FROM src
WHERE ARRAY_LENGTH(a) = 4
   OR (ARRAY_LENGTH(a) = 5 AND a[OFFSET(4)] = '');

-- OUTC
CREATE OR REPLACE TABLE `PROJE_ID.faers.outc` AS
WITH src AS (
  SELECT
    CONCAT('20', UPPER(REGEXP_EXTRACT(_FILE_NAME, r'(?i)/OUTC(\d{2}Q\d)[^/]*\.txt$'))) AS quarter,
    SPLIT(RTRIM(line, '\r'), '$') AS a
  FROM `PROJE_ID.faers.ext_lines`
  WHERE REGEXP_CONTAINS(_FILE_NAME, r'(?i)/OUTC\d{2}Q\d[^/]*\.txt$')
    AND REGEXP_CONTAINS(line, r'^\d')
)
SELECT
  quarter,
  NULLIF(a[SAFE_OFFSET(0)], '') AS primaryid,
  NULLIF(a[SAFE_OFFSET(1)], '') AS caseid,
  NULLIF(a[SAFE_OFFSET(2)], '') AS outc_cod
FROM src
WHERE ARRAY_LENGTH(a) = 3
   OR (ARRAY_LENGTH(a) = 4 AND a[OFFSET(3)] = '');

-- RPSR
CREATE OR REPLACE TABLE `PROJE_ID.faers.rpsr` AS
WITH src AS (
  SELECT
    CONCAT('20', UPPER(REGEXP_EXTRACT(_FILE_NAME, r'(?i)/RPSR(\d{2}Q\d)[^/]*\.txt$'))) AS quarter,
    SPLIT(RTRIM(line, '\r'), '$') AS a
  FROM `PROJE_ID.faers.ext_lines`
  WHERE REGEXP_CONTAINS(_FILE_NAME, r'(?i)/RPSR\d{2}Q\d[^/]*\.txt$')
    AND REGEXP_CONTAINS(line, r'^\d')
)
SELECT
  quarter,
  NULLIF(a[SAFE_OFFSET(0)], '') AS primaryid,
  NULLIF(a[SAFE_OFFSET(1)], '') AS caseid,
  NULLIF(a[SAFE_OFFSET(2)], '') AS rpsr_cod
FROM src
WHERE ARRAY_LENGTH(a) = 3
   OR (ARRAY_LENGTH(a) = 4 AND a[OFFSET(3)] = '');

-- THER
CREATE OR REPLACE TABLE `PROJE_ID.faers.ther` AS
WITH src AS (
  SELECT
    CONCAT('20', UPPER(REGEXP_EXTRACT(_FILE_NAME, r'(?i)/THER(\d{2}Q\d)[^/]*\.txt$'))) AS quarter,
    SPLIT(RTRIM(line, '\r'), '$') AS a
  FROM `PROJE_ID.faers.ext_lines`
  WHERE REGEXP_CONTAINS(_FILE_NAME, r'(?i)/THER\d{2}Q\d[^/]*\.txt$')
    AND REGEXP_CONTAINS(line, r'^\d')
)
SELECT
  quarter,
  NULLIF(a[SAFE_OFFSET(0)], '') AS primaryid,
  NULLIF(a[SAFE_OFFSET(1)], '') AS caseid,
  NULLIF(a[SAFE_OFFSET(2)], '') AS dsg_drug_seq,
  NULLIF(a[SAFE_OFFSET(3)], '') AS start_dt,
  NULLIF(a[SAFE_OFFSET(4)], '') AS end_dt,
  NULLIF(a[SAFE_OFFSET(5)], '') AS dur,
  NULLIF(a[SAFE_OFFSET(6)], '') AS dur_cod
FROM src
WHERE ARRAY_LENGTH(a) = 7
   OR (ARRAY_LENGTH(a) = 8 AND a[OFFSET(7)] = '');

-- INDI
CREATE OR REPLACE TABLE `PROJE_ID.faers.indi` AS
WITH src AS (
  SELECT
    CONCAT('20', UPPER(REGEXP_EXTRACT(_FILE_NAME, r'(?i)/INDI(\d{2}Q\d)[^/]*\.txt$'))) AS quarter,
    SPLIT(RTRIM(line, '\r'), '$') AS a
  FROM `PROJE_ID.faers.ext_lines`
  WHERE REGEXP_CONTAINS(_FILE_NAME, r'(?i)/INDI\d{2}Q\d[^/]*\.txt$')
    AND REGEXP_CONTAINS(line, r'^\d')
)
SELECT
  quarter,
  NULLIF(a[SAFE_OFFSET(0)], '') AS primaryid,
  NULLIF(a[SAFE_OFFSET(1)], '') AS caseid,
  NULLIF(a[SAFE_OFFSET(2)], '') AS indi_drug_seq,
  NULLIF(a[SAFE_OFFSET(3)], '') AS indi_pt
FROM src
WHERE ARRAY_LENGTH(a) = 4
   OR (ARRAY_LENGTH(a) = 5 AND a[OFFSET(4)] = '');

-- DELETED: silinen vakalar. Dosya adları yıllara göre değişiyor:
--   DELE19Q1.txt · ADR19Q3DeletedCases.txt · 20Q4DeletedCases.txt · DELETE21Q4.txt
-- (AllDeletedCases.txt adında çeyrek olmadığı için dışarıda kalır)
CREATE OR REPLACE TABLE `PROJE_ID.faers.deleted_cases` AS
SELECT DISTINCT
  CONCAT('20', UPPER(REGEXP_EXTRACT(_FILE_NAME, r'(?i)/(?:DELETE|DELE|ADR)?(\d{2}Q\d)[^/]*\.txt$'))) AS quarter,
  REGEXP_EXTRACT(line, r'^\s*(\d+)') AS caseid
FROM `PROJE_ID.faers.ext_lines`
WHERE REGEXP_CONTAINS(_FILE_NAME, r'(?i)/(?:DELETE\d{2}Q\d|DELE\d{2}Q\d|(?:ADR)?\d{2}Q\dDeletedCases)[^/]*\.txt$')
  AND REGEXP_CONTAINS(line, r'^\s*\d');


-- ALL DELETED CASES: toplu silinen vakalar listesi, ayrı tablo
-- (2019Q1 paketinde geldi; çeyrek dosyası olmayan dönemlerin silinenlerini kapsar)
CREATE OR REPLACE TABLE `PROJE_ID.faers.all_deleted_cases` AS
SELECT DISTINCT REGEXP_EXTRACT(line, r'^\s*(\d+)') AS caseid
FROM `PROJE_ID.faers.ext_lines`
WHERE REGEXP_CONTAINS(_FILE_NAME, r'(?i)/AllDeletedCases\.txt$')
  AND REGEXP_CONTAINS(line, r'^\s*\d');


-- ---------------------------------------------------------------------
-- 4) Kontrol: çeyrek başına satır sayıları
-- ---------------------------------------------------------------------
SELECT 'demo' AS tablo, quarter, COUNT(*) AS satir FROM `PROJE_ID.faers.demo` GROUP BY quarter
UNION ALL SELECT 'drug', quarter, COUNT(*) FROM `PROJE_ID.faers.drug` GROUP BY quarter
UNION ALL SELECT 'reac', quarter, COUNT(*) FROM `PROJE_ID.faers.reac` GROUP BY quarter
UNION ALL SELECT 'deleted_cases', quarter, COUNT(*) FROM `PROJE_ID.faers.deleted_cases` GROUP BY quarter
UNION ALL SELECT 'all_deleted_cases', 'ALL', COUNT(*) FROM `PROJE_ID.faers.all_deleted_cases`
ORDER BY quarter, tablo;