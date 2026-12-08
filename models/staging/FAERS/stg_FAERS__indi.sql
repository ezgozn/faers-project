with 

source as (

    select * from {{ source('FAERS', 'indi') }}

),

renamed as (

    select
        quarter,
        primaryid,
        caseid,
        indi_drug_seq,
        indi_pt

    from source

)

select * from renamed