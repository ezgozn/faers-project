with 

source as (

    select * from {{ source('FAERS', 'indi') }}

),

renamed as (

    select
        quarter,
        primaryid as primary_id,
        caseid as case_id,
        indi_drug_seq as drug_seq,
        indi_pt as pt

    from source

)

select * from renamed