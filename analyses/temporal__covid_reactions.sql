select
    pt,
    count(*) as record_count
from {{ ref('int_FAERS__reac') }}
where lower(pt) like '%covid%'
group by pt
order by record_count desc