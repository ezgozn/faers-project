with outc as (

    select *
    from {{ ref('stg_FAERS__outc') }}

),

demo as (

    select primary_id, quarter
    from {{ ref('stg_FAERS__demo') }}

)

select outc.*
from outc
inner join demo
    on outc.primary_id = demo.primary_id
    and outc.quarter = demo.quarter