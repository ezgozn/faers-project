select active_ingredient,
       count(distinct active_ingredient_raw) as variants,
       string_agg(distinct active_ingredient_raw, ' | ') as merged_from
from {{ ref('stg_FAERS__drug') }}
group by 1
having count(distinct active_ingredient_raw) > 1
order by variants desc