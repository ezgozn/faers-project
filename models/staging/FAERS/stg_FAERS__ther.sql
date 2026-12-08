with 

source as (

    select * from {{ source('FAERS', 'ther') }}

),

renamed as (

    select
        quarter,
        primaryid,
        caseid,
        dsg_drug_seq,
        start_dt,
        end_dt,
        dur,
        dur_cod

    from source

)

select * from renamed