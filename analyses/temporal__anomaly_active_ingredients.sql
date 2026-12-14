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

dyspepsia_cases as (

    select distinct
        t.case_id,
        t.primary_id,
        t.quarter,
        i.drug_seq

    from target_cases t

    inner join dyspepsia_drugs i
        on t.primary_id = i.primary_id
        and t.quarter = i.quarter

),

total_cases as (

    select
        count(distinct case_id) as total_case_count

    from dyspepsia_cases

),

normalized_drugs as (

    select distinct
        t.case_id,

        case
            when upper(trim(d.active_ingredient)) in (
                'RANITIDINE',
                'RANITIDINE HYDROCHLORIDE'
            ) then 'RANITIDINE'

            else coalesce(
                nullif(upper(trim(d.active_ingredient)), ''),
                'UNKNOWN'
            )
        end as active_ingredient

    from dyspepsia_cases t

    inner join {{ ref('int_FAERS__drug') }} d
        on t.primary_id = d.primary_id
        and t.quarter = d.quarter
        and t.drug_seq = d.drug_sequence_number

    where d.drug_role_code in ('PS', 'SS')

),

drug_counts as (

    select
        active_ingredient,
        count(distinct case_id) as case_count

    from normalized_drugs

    group by active_ingredient

)

select
    d.active_ingredient,
    d.case_count,
    t.total_case_count,

    round(
        safe_divide(
            d.case_count,
            t.total_case_count
        ) * 100,
        2
    ) as case_share

from drug_counts d

cross join total_cases t

order by d.case_count desc