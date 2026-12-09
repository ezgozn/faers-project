{#
  FAERS '$' ayraçlı ASCII dosyalarını ext_lines harici tablosundan ayrıştırır.
  prefix  : dosya adı öneki (DEMO, DRUG, ...)
  columns : sütun adları, dosyadaki sırayla
  quarter : dosya adındaki '19Q3' -> '2019Q3'
  Başlık satırı (sayıyla başlamaz) ve parça sayısı tutmayan bozuk satırlar elenir.
#}
{% macro faers_parse(prefix, columns) %}
{%- set n = columns | length -%}
SELECT
  quarter,
{%- for c in columns %}
  NULLIF(a[SAFE_OFFSET({{ loop.index0 }})], '') AS {{ c }}{{ "," if not loop.last }}
{%- endfor %}
FROM (
  SELECT
    CONCAT('20', UPPER(REGEXP_EXTRACT(_FILE_NAME, r'(?i)/{{ prefix }}(\d{2}Q\d)[^/]*\.txt$'))) AS quarter,
    SPLIT(RTRIM(line, '\r'), '$') AS a
  FROM {{ source('faers_raw', 'ext_lines') }}
  WHERE REGEXP_CONTAINS(_FILE_NAME, r'(?i)/{{ prefix }}\d{2}Q\d[^/]*\.txt$')
    AND REGEXP_CONTAINS(line, r'^\d')
) AS src
WHERE ARRAY_LENGTH(a) = {{ n }}
   OR (ARRAY_LENGTH(a) = {{ n + 1 }} AND a[OFFSET({{ n }})] = '')
{% endmacro %}


{# FAERS tarihleri YYYYMMDD, YYYYMM veya YYYY olabilir; yalnızca tam tarihler DATE'e çevrilir. #}
{% macro faers_date(col) -%}
  IF(LENGTH({{ col }}) = 8, SAFE.PARSE_DATE('%Y%m%d', {{ col }}), NULL)
{%- endmacro %}
