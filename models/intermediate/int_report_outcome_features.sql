{{ config(materialized='view') }}

with drugs as (

    select
        primary_id,
        drug_sequence_number,
        drug_role_code,
        nullif(upper(trim(drug_name)), '')
            as drug_name

    from {{ ref('int_FAERS__drug') }}

),

aggregated as (

    select
        primary_id,

        count(distinct drug_sequence_number)
            as drug_count,

        count(distinct drug_name)
            as distinct_drug_count,

        count(distinct case
            when drug_role_code = 'PS'
            then drug_sequence_number
        end) as primary_suspect_count,

        count(distinct case
            when drug_role_code = 'C'
            then drug_sequence_number
        end) as concomitant_drug_count

    from drugs

    group by primary_id

),

features as (

    select
        *,

        case
            when distinct_drug_count = 0 then 'Unknown'
            when distinct_drug_count = 1 then '1'
            when distinct_drug_count < 5 then '2-4'
            when distinct_drug_count < 10 then '5-9'
            else '10+'
        end as drug_count_group,

        case
            when distinct_drug_count > 0
            then distinct_drug_count > 1
        end as has_multiple_drugs,

        case
            when distinct_drug_count > 0
            then distinct_drug_count >= 5
        end as has_five_plus_drugs

    from aggregated

)

select *
from features