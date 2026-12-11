{{ config(materialized='table') }}

select
    case_id,
    primary_id,
    quarter,
    outcome_1,
    outcome_2,
    outcome_pair

from {{ ref('int_case_outcome_pairs') }}