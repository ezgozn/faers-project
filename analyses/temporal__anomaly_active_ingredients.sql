with target_cases as (

    select distinct
        i.case_id,
        i.primary_id,
        i.quarter

    from {{ ref('int_temporal__indications') }} i

    inner join {{ ref('int_temporal__reactions') }} r
        on i.primary_id = r.primary_id
        and i.quarter = r.quarter

    where i.indication_category = 'Gastrointestinal'
        and i.covid_period = 'COVID'
        and r.reaction_category = 'Cancer'

),

dyspepsia_drugs as (

    select distinct
        primary_id,
        quarter,
        drug_seq

    from {{ ref('int_FAERS__indi') }}

    where upper(trim(indi_pt)) = 'DYSPEPSIA'

),

drug_counts as (

    select
        coalesce(
            nullif(upper(trim(d.active_ingredient)), ''),
            'UNKNOWN'
        ) as active_ingredient,

        count(distinct t.case_id) as case_count

    from target_cases t

    inner join dyspepsia_drugs i
        on t.primary_id = i.primary_id
        and t.quarter = i.quarter

    inner join {{ ref('int_FAERS__drug') }} d
        on i.primary_id = d.primary_id
        and i.quarter = d.quarter
        and i.drug_seq = d.drug_sequence_number

    where d.drug_role_code in ('PS', 'SS')

    group by active_ingredient

)

select
    active_ingredient,
    case_count,

    safe_divide(
        case_count,
        261932
    ) * 100 as case_share

from drug_counts

order by case_count desc