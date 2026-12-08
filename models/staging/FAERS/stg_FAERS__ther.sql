with 

source as (

    select * from {{ source('FAERS', 'ther') }}

),

renamed as (

    select
        quarter,
        primaryid as primary_id,
        caseid as case_id,
        dsg_drug_seq as drug_sequence_number,
        start_dt as start_date,
        end_dt as nd_date,
        dur as duration,
        dur_cod as duration_unit

    from source

)

select * from renamed