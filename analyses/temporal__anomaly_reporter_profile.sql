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

ranitidine_cases as (

    select distinct
        t.case_id

    from target_cases t

    inner join {{ ref('int_FAERS__indi') }} i
        on t.primary_id = i.primary_id
        and t.quarter = i.quarter

    inner join {{ ref('int_FAERS__drug') }} d
        on i.primary_id = d.primary_id
        and i.quarter = d.quarter
        and i.drug_seq = d.drug_sequence_number

    where upper(trim(i.indi_pt)) = 'DYSPEPSIA'

        and d.drug_role_code in ('PS', 'SS')

        and upper(trim(d.active_ingredient)) in (
            'RANITIDINE',
            'RANITIDINE HYDROCHLORIDE'
        )

),

reporter_profile as (

    select
        c.case_id,

        case
            when r.case_id is not null
                then 'Ranitidine Anomaly Group'
            else 'Other COVID Reports'
        end as report_group,

        coalesce(
            nullif(upper(trim(d.reporter_occupation_code)), ''),
            'UNKNOWN'
        ) as reporter_code

    from {{ ref('int_temporal__cases') }} c

    inner join {{ ref('int_FAERS__demo') }} d
        on c.primary_id = d.primary_id
        and c.quarter = d.quarter

    left join ranitidine_cases r
        on c.case_id = r.case_id

    where c.covid_period = 'COVID'

),

reporter_counts as (

    select
        report_group,
        reporter_code,
        count(distinct case_id) as case_count

    from reporter_profile

    group by
        report_group,
        reporter_code

)

select
    report_group,
    reporter_code,

    case reporter_code
        when 'MD' then 'Physician'
        when 'PH' then 'Pharmacist'
        when 'OT' then 'Other Health Professional'
        when 'HP' then 'Health Professional'
        when 'LW' then 'Lawyer'
        when 'CN' then 'Consumer'
        when 'C' then 'Consumer'
        else 'Unknown / Other'
    end as reporter_type,

    case_count,

    sum(case_count) over (
        partition by report_group
    ) as total_group_cases,

    round(
        safe_divide(
            case_count,
            sum(case_count) over (
                partition by report_group
            )
        ) * 100,
        2
    ) as reporter_share

from reporter_counts

order by
    report_group,
    case_count desc