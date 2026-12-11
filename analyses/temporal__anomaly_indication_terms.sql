with gastro_cases as (

    select distinct
        case_id,
        primary_id,
        quarter

    from {{ ref('int_temporal__indications') }}

    where indication_category = 'Gastrointestinal'
        and covid_period = 'COVID'

),

cancer_cases as (

    select distinct
        primary_id,
        quarter

    from {{ ref('int_temporal__reactions') }}

    where reaction_category = 'Cancer'

),

target_cases as (

    select
        g.case_id,
        g.primary_id,
        g.quarter

    from gastro_cases g

    inner join cancer_cases c
        on g.primary_id = c.primary_id
        and g.quarter = c.quarter

),

gastro_terms as (

    select distinct
        upper(trim(term)) as term

    from {{ ref('stg_FAERS__pt_category_mapping') }}

    where category = 'Gastrointestinal'

),

term_counts as (

    select
        upper(trim(i.indi_pt)) as indication_pt,
        count(distinct t.case_id) as case_count

    from target_cases t

    inner join {{ ref('int_FAERS__indi') }} i
        on t.primary_id = i.primary_id
        and t.quarter = i.quarter

    inner join gastro_terms g
        on upper(trim(i.indi_pt)) = g.term

    group by indication_pt

)

select
    indication_pt,
    case_count,

    safe_divide(
        case_count,
        333953
    ) * 100 as case_share

from term_counts

order by case_count desc