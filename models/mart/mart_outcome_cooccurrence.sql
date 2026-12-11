{{ config(materialized='table') }}

select
    case_id,
    outcome_1,
    outcome_2

from {{ ref('int_case_outcome_pairs') }}