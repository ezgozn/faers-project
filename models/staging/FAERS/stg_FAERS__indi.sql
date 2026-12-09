with 

source as (

    select * from {{ source('FAERS', 'indi') }}

),

renamed as (

    select
        quarter,
        primaryid as primary_id,
        caseid as case_id,
        SAFE_CAST(indi_drug_seq AS INT64) as drug_seq,
        {{ clean_name('indi_pt') }} as indi_pt

    from source

)

select * from renamed