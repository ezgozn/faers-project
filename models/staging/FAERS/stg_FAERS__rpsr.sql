with 

source as (

    select * from {{ source('FAERS', 'rpsr') }}

),

renamed as (

    select
        quarter,
        primaryid,
        caseid,
        rpsr_cod

    from source

)

select * from renamed