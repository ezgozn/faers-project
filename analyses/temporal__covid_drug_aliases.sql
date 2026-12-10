select
    drug_name,
    active_ingredient,
    count(*) as record_count
from {{ ref('int_FAERS__drug') }}
where
    regexp_contains(
        upper(drug_name),
        r'COMIRNATY|SPIKEVAX|VAXZEVRIA|NUVAXOVID|COVISHIELD|CORONAVAC|COVAXIN'
    )
    or upper(active_ingredient) in (
        'TOZINAMERAN',
        'ELASOMERAN',
        'CX-024414',
        'AZD-1222',
        'AD26.COV2.S'
    )
group by
    drug_name,
    active_ingredient
having count(*) >= 100
order by record_count desc