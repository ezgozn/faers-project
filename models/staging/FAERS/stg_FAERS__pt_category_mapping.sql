with 

source as (

    select * from {{ source('FAERS', 'pt_category_mapping') }}

),

renamed as (

    select
        term,
        category,
        category_group,
        total_count,
        event_count,
        indication_count

    from source

)

select * from renamed