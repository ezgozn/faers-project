-- Metin sütunlarını karşılaştırma ve gruplama için standart hale getirir:
--   birden fazla boşluğu teke indirir, baştaki/sondaki boşlukları siler,
--   büyük harfe çevirir, boş kalan değeri NULL yapar.
{% macro clean_text(col) %}
  NULLIF(UPPER(TRIM(REGEXP_REPLACE({{ col }}, r'\s+', ' '))), '')
{% endmacro %}

-- İlaç, olay, endikasyon ve üretici adları için: clean_text'e ek olarak
-- baştaki ve sondaki gereksiz noktalama işaretlerini de siler.
--   ".ASPIRIN" -> "ASPIRIN"   |   "\"Tylenol\"" -> "TYLENOL"   |   "Vitamin D3." -> "VITAMIN D3"
-- Baştaki nokta rakamdan hemen önceyse korunur: ".5% LIDOCAINE" değişmez.
{% macro clean_name(col) %}
  NULLIF(UPPER(TRIM(
    RTRIM(
      REGEXP_REPLACE(
        TRIM(REGEXP_REPLACE({{ col }}, r'\s+', ' ')),
        r'^[ .,;:*"-]+([^0-9])', r'\1'),
      ' .,;:*-"')
  )), '')
{% endmacro %}