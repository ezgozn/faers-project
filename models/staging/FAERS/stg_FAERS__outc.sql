with 

source as (

    select * from {{ source('FAERS', 'outc') }}

),

renamed as (

    select
        quarter,
        primaryid,
        caseid,
        outc_cod

    from source

)

select * from renamed