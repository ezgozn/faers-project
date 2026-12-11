{{ config(materialized='view') }}

with drugs as (

    select
        primary_id,
        drug_sequence_number,
        drug_role_code,

        case
            when upper(trim(drug_name)) in (
                '', 'N/A', 'UNKNOWN', 'NONE',
                'UNK', 'NA', 'NOT REPORTED',
                'UNSPECIFIED'
            ) then null

            else upper(trim(drug_name))
        end as drug_name,

        case
            when upper(trim(administration_route)) in (
                '', 'UNKNOWN', 'UNK', 'N/A',
                'NA', 'NOT REPORTED', 'UNSPECIFIED'
            ) then null

            else upper(trim(administration_route))
        end as administration_route

    from {{ ref('int_FAERS__drug') }}

),

report_features as (

    select
        primary_id,

        count(distinct drug_sequence_number)
            as drug_count,

        count(distinct drug_name)
            as distinct_drug_count,

        count(distinct if(
            drug_role_code = 'PS',
            drug_sequence_number,
            null
        )) as primary_suspect_count,

        count(distinct if(
            drug_role_code = 'C',
            drug_sequence_number,
            null
        )) as concomitant_drug_count,

        array_agg(
            distinct administration_route
            ignore nulls
            order by administration_route
        ) as administration_routes,

        count(distinct administration_route)
            as distinct_route_count

    from drugs

    group by primary_id

)

select
    *,

    case
        when distinct_drug_count = 0 then 'Unknown'
        when distinct_drug_count = 1 then '1'
        when distinct_drug_count between 2 and 4 then '2-4'
        when distinct_drug_count between 5 and 9 then '5-9'
        else '10+'
    end as drug_count_group,

    case
        when distinct_drug_count = 0 then 5
        when distinct_drug_count = 1 then 1
        when distinct_drug_count between 2 and 4 then 2
        when distinct_drug_count between 5 and 9 then 3
        else 4
    end as drug_count_group_order,

    distinct_drug_count > 1
        as has_multiple_drugs,

    distinct_drug_count >= 5
        as has_five_plus_drugs,

    distinct_route_count > 1
        as has_multiple_routes,

    distinct_route_count > 0
        as has_known_route

from report_features