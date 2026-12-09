with demo as (

    select *
    from {{ ref('stg_FAERS__demo') }}

)

select *
from demo