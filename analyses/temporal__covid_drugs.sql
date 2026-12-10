select
    drug_name,
    active_ingredient,
    count(*) as record_count
from {{ ref('int_FAERS__drug') }}
where
    lower(drug_name) like '%covid%'
    or lower(active_ingredient) like '%covid%'
group by
    drug_name,
    active_ingredient
having count(*) >= 100
order by record_count desc