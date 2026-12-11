{{ config(
    materialized='table',
    cluster_by=['category_id', 'case_id']
) }}

select
    c.case_id,
    d.category_id

from {{ ref('int_case_clinical_categories') }} c

inner join {{ ref('mart_dim_clinical_categories') }} d
    on c.category_type = d.category_type
    and c.category = d.category