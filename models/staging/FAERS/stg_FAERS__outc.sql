with 

source as (

    select * from {{ source('FAERS', 'outc') }}

),

renamed as (

    select
        quarter,
        primaryid as primary_id,
        caseid as case_id,
        {{ clean_text('outc_cod') }} as outcome_code

    from source

)

select * from renamed