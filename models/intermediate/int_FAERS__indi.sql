with indi as (

    select *
    from {{ ref('stg_FAERS__indi') }}

),

demo as (

    select primary_id, quarter
    from {{ ref('stg_FAERS__demo') }}

)

select indi.*
from indi
inner join demo
    on indi.primary_id = demo.primary_id
    and indi.quarter = demo.quarter