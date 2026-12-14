-- Etken madde adlarından tuz ve hidrat eklerini siler, aynı maddenin farklı
-- tuz formlarını tek isimde birleştirir. Kombinasyon ürünleri ("A\B") her bileşen
-- için ayrı ayrı temizlenir.
--   "RANITIDINE HYDROCHLORIDE"      -> "RANITIDINE"
--   "AMLODIPINE BESYLATE\VALSARTAN" -> "AMLODIPINE\VALSARTAN"
-- Tuz eki silinince geriye sadece mineral/element ya da farklı bir maddenin kökü
-- kalıyorsa orijinal isim korunur:
--   "SODIUM CHLORIDE", "ETHYL CHLORIDE", "EDETATE DISODIUM", "DEXTRAN SULFATE SODIUM" değişmez.
-- Esterler ve ön ilaç formları ayrı kalır: "TENOFOVIR DISOPROXIL", "FLUTICASONE PROPIONATE".
-- Ek silindikten sonra sonda kalan virgül de temizlenir:
--   "SODIUM PHOSPHATE, DIBASIC, ANHYDROUS" -> "SODIUM PHOSPHATE, DIBASIC"
{% macro normalize_ingredient(col) %}
(
    select array_to_string(array_agg(
        case
            when s = ''
              or s in (
                  -- mineraller / elementler
                  'SODIUM','POTASSIUM','CALCIUM','MAGNESIUM','LITHIUM','ZINC',
                  'FERROUS','FERRIC','IRON','ALUMINUM','ALUMINIUM','AMMONIUM','BARIUM','SILVER',
                  'MANGANESE','CUPRIC','COPPER','STRONTIUM','NICKEL','BISMUTH','CHROMIUM',
                  'CHROMIC','SELENIUM','COBALT','LEAD',
                  -- tuzu silinince farklı bir maddeye dönüşenler
                  'ETHYL','METHYL','EDETATE','DEXTRAN'
              )
            then p else s
        end
        order by off), '\\')
    from (
        select
            trim(p) as p,
            off,
            trim(rtrim(regexp_replace(
                trim(p),
                r'(\s+(HYDROCHLORIDE|DIHYDROCHLORIDE|HCL|HYDROBROMIDE|HBR|BROMIDE|CHLORIDE|SULFATE|SULPHATE|BISULFATE|PHOSPHATE|DIPHOSPHATE|MALEATE|MESYLATE|MESILATE|DIMESYLATE|BESYLATE|BESILATE|TOSYLATE|TARTRATE|BITARTRATE|CITRATE|FUMARATE|HEMIFUMARATE|SUCCINATE|ACETATE|MALATE|LACTATE|GLUCONATE|NITRATE|OXALATE|CARBONATE|PAMOATE|XINAFOATE|HYCLATE|ERBUMINE|TROMETHAMINE|MEGLUMINE|SODIUM|DISODIUM|POTASSIUM|CALCIUM|MAGNESIUM|MONOHYDRATE|DIHYDRATE|TRIHYDRATE|HEMIHYDRATE|SESQUIHYDRATE|PENTAHYDRATE|HEPTAHYDRATE|HYDRATE|ANHYDROUS))+$',
                ''
            ), ' ,')) as s
        from unnest(split(upper({{ col }}), '\\')) as p with offset off
    )
)
{% endmacro %}