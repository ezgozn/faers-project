with cases as (

    select
        case_id,
        primary_id,
        quarter,
        report_year,
        report_quarter,
        report_month,
        covid_period

    from {{ ref('int_temporal__cases') }}

),

indications as (

    select
        primary_id,
        quarter,
        upper(trim(indi_pt)) as indi_pt

    from {{ ref('int_FAERS__indi') }}

),

mapping as (

    select
        upper(trim(term)) as term,
        category,
        category_group

    from {{ ref('stg_FAERS__pt_category_mapping') }}

),

categorized_indications as (

    select distinct
        i.primary_id,
        i.quarter,

        case
            when i.indi_pt is null or i.indi_pt = ''
                then 'Missing indication'
            when m.term is null
                then 'Unmapped indication'
            else m.category
        end as indication_category,

        coalesce(
            m.category_group,
            'Other'
        ) as indication_category_group

    from indications i

    left join mapping m
        on i.indi_pt = m.term

),

case_indications as (

    select
        c.*,

        coalesce(
            i.indication_category,
            'No indication'
        ) as indication_category,

        coalesce(
            i.indication_category_group,
            'Other'
        ) as indication_category_group

    from cases c

    left join categorized_indications i
        on c.primary_id = i.primary_id
        and c.quarter = i.quarter

)

select *
from case_indications