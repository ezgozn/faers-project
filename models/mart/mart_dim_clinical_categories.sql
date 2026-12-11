{{ config(materialized='table') }}

with categories as (

    select distinct

        category_type,
        category,
        category_group,
        is_unknown_category,
        is_clinical_comparison_category

    from {{ ref('int_case_clinical_categories') }}

)

select

    farm_fingerprint(
        to_json_string(
            struct(category_type, category)
        )
    ) as category_id,

    category_type,

    category,

    category_group,

    is_unknown_category,

    is_clinical_comparison_category

from categories