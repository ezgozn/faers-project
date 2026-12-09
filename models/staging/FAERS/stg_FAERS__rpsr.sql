with 

source as (

    select * from {{ source('FAERS', 'rpsr') }}

),

renamed as (

    select
        quarter,
        primaryid as primary_id,
        caseid as case_id,
        {{ clean_text('rpsr_cod') }} as report_source_code

    from source

)

select * from renamed