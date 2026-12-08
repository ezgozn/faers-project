with 

source as (

    select * from {{ source('FAERS', 'reac') }}

),

renamed as (

    select
        quarter,
        primaryid,
        caseid,
        pt,
        drug_rec_act

    from source

)

select * from renamed