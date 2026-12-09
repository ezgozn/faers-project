with 

source as (

    select * from {{ source('FAERS', 'ther') }}

),

renamed as (

    select
        quarter,
        primaryid as primary_id,
        caseid as case_id,
        SAFE_CAST(dsg_drug_seq AS INT64) as drug_sequence_number,
        SAFE.PARSE_DATE('%Y%m%d', CAST(start_dt AS STRING)) as start_date,
        SAFE.PARSE_DATE('%Y%m%d', CAST(end_dt AS STRING)) as end_date

    from source

)

select * from renamed