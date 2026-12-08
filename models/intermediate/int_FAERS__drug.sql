with drug as (

    select *
    from {{ ref('stg_FAERS__drug') }}

),

demo as (

    select primary_id, quarter
    from {{ ref('stg_FAERS__demo') }}

)

select drug.*
from drug
inner join demo
    on drug.primary_id = demo.primary_id
    and drug.quarter = demo.quarter