with ther as (

    select *
    from {{ ref('stg_FAERS__ther') }}

),

demo as (

    select primary_id, quarter
    from {{ ref('stg_FAERS__demo') }}

)

select ther.*,
    case
        when ther.start_date is not null
            and ther.end_date is not null
            and ther.end_date >= start_date
        then date_diff(
            ther.end_date,
            ther.start_date,
            day
        )
        else null
    end as treatment_duration
from ther
inner join demo
    on ther.primary_id = demo.primary_id
    and ther.quarter = demo.quarter