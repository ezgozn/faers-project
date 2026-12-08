with rpsr as (

    select *
    from {{ ref('stg_FAERS__rpsr') }}

),

demo as (

    select primary_id, quarter
    from {{ ref('stg_FAERS__demo') }}

)

select rpsr.*
from rpsr
inner join demo
    on rpsr.primary_id = demo.primary_id
    and rpsr.quarter = demo.quarter