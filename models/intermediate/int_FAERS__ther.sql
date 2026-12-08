with ther as (

    select *
    from {{ ref('stg_FAERS__ther') }}

),

demo as (

    select primary_id, quarter
    from {{ ref('stg_FAERS__demo') }}

)

select ther.*
from ther
inner join demo
    on ther.primary_id = demo.primary_id
    and ther.quarter = demo.quarter