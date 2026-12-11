with gastro_cases as (

    select distinct
        case_id,
        primary_id,
        quarter

    from {{ ref('int_temporal__indications') }}

    where indication_category = 'Gastrointestinal'
        and covid_period = 'COVID'

),

cancer_terms as (

    select distinct
        upper(trim(term)) as pt

    from {{ ref('stg_FAERS__pt_category_mapping') }}

    where category = 'Cancer'

),

cancer_reactions as (

    select distinct
        r.primary_id,
        r.quarter,
        upper(trim(r.pt)) as pt

    from {{ ref('int_FAERS__reac') }} r

    inner join cancer_terms t
        on upper(trim(r.pt)) = t.pt

),

term_counts as (

    select
        r.pt,
        count(distinct g.case_id) as case_count

    from gastro_cases g

    inner join cancer_reactions r
        on g.primary_id = r.primary_id
        and g.quarter = r.quarter

    group by r.pt

)

select
    pt,
    case_count,

    safe_divide(
        case_count,
        333953
    ) * 100 as cancer_cases_share

from term_counts

order by case_count desc