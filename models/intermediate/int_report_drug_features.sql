{{ config(materialized='view') }}

with drugs as (

    select
        report_id,
        drug_sequence_number,
        drug_role_code,

        case
            when upper(trim(drug_name)) in (
                '', 'N/A', 'UNKNOWN', 'NONE',
                'UNK', 'NA', 'NOT REPORTED',
                'UNSPECIFIED'
            ) then null
            else upper(trim(drug_name))
        end as normalized_drug_name,

        nullif(
            upper(trim(active_ingredient)), ''
        ) as normalized_active_ingredient

    from {{ ref('int_FAERS__drug') }}

),

aggregated as (

    select
        report_id,

        -- Drug count features

        count(*) as drug_record_count,

        count(distinct drug_sequence_number)
            as drug_sequence_count,

        count(distinct normalized_drug_name)
            as distinct_drug_count,

        count(distinct normalized_active_ingredient)
            as active_ingredient_count,

        -- Drug role features

        count(distinct if(
            drug_role_code = 'PS',
            drug_sequence_number, null
        )) as primary_suspect_count,

        count(distinct if(
            drug_role_code = 'SS',
            drug_sequence_number, null
        )) as secondary_suspect_count,

        count(distinct if(
            drug_role_code = 'C',
            drug_sequence_number, null
        )) as concomitant_drug_count,

        count(distinct if(
            drug_role_code = 'I',
            drug_sequence_number, null
        )) as interacting_drug_count,

        -- Data quality features

        countif(normalized_drug_name is null)
            as missing_drug_name_count,

        countif(normalized_active_ingredient is null)
            as missing_ingredient_count

    from drugs

    group by report_id

),

features as (

    select
        *,

        drug_record_count - drug_sequence_count
            as duplicate_sequence_count,

        drug_sequence_count - distinct_drug_count
            as sequence_name_count_difference,

        safe_divide(
            drug_sequence_count,
            nullif(distinct_drug_count, 0)
        ) as sequence_to_name_ratio,

        safe_divide(
            drug_record_count - missing_ingredient_count,
            drug_record_count
        ) as ingredient_coverage,

        safe_divide(
            drug_record_count - missing_drug_name_count,
            drug_record_count
        ) as drug_name_coverage,

        -- Dashboard features

        case
            when distinct_drug_count = 0 then 'Unknown'
            when distinct_drug_count = 1 then '1'
            when distinct_drug_count < 5 then '2-4'
            when distinct_drug_count < 10 then '5-9'
            else '10+'
        end as drug_count_group,

        case
            when distinct_drug_count = 0 then 5
            when distinct_drug_count = 1 then 1
            when distinct_drug_count < 5 then 2
            when distinct_drug_count < 10 then 3
            else 4
        end as drug_count_group_order,

        case
            when distinct_drug_count > 0
            then distinct_drug_count >= 5
        end as has_five_plus_drugs,

        case
            when distinct_drug_count > 0
            then distinct_drug_count > 1
        end as has_multiple_drugs

    from aggregated

)

select *
from features