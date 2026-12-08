with reac as (

    select *
    from {{ ref('stg_FAERS__reac') }}

),

demo as (

    select primary_id, quarter
    from {{ ref('stg_FAERS__demo') }}

)

select reac.*
from reac
inner join demo
    on reac.primary_id = demo.primary_id
    and reac.quarter = demo.quarter