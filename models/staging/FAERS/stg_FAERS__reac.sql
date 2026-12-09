with 

source as (

    select * from {{ source('FAERS', 'reac') }}

),

renamed as (

    select
        quarter,
        primaryid as primary_id,
        caseid as case_id,
        {{ clean_text('pt') }} as pt,
        {{ clean_text('drug_rec_act') }} as drug_recurrence_reaction

    from source

)

select * from renamed