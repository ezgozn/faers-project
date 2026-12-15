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

geographical_profile as (

    select
        c.case_id,

        case
            when r.case_id is not null
                then 'Ranitidine Anomaly Group'
            else 'Other COVID Reports'
        end as report_group,

        upper(trim(d.event_occurrence_country))
            as event_country,

        upper(trim(d.reporter_country))
            as reporter_country

    from {{ ref('int_temporal__cases') }} c

    inner join {{ ref('int_FAERS__demo') }} d
        on c.primary_id = d.primary_id
        and c.quarter = d.quarter

    left join ranitidine_cases r
        on c.case_id = r.case_id

    where c.covid_period = 'COVID'

),

country_profiles as (

    select
        case_id,
        report_group,
        'Event Occurrence Country' as country_type,
        event_country as country_code

    from geographical_profile

    union all

    select
        case_id,
        report_group,
        'Reporter Country' as country_type,
        reporter_country as country_code

    from geographical_profile

),

country_classification as (

    select
        case_id,
        report_group,
        country_type,

        case
            when country_code is null
                or country_code in (
                    '',
                    'UNKNOWN',
                    'NOT SPECIFIED',
                    'UNSPECIFIED',
                    'XX',
                    'ZZ'
                )
                then 'Unknown'

            when country_code = 'US'
                then 'United States'

            when regexp_contains(
                country_code, r'^[A-Z]{2}$'
            )
                then 'Other Countries'

            else 'Unknown'
        end as geographical_group

    from country_profiles

),

country_counts as (

    select
        report_group,
        country_type,
        geographical_group,
        count(distinct case_id) as case_count

    from country_classification

    group by
        report_group,
        country_type,
        geographical_group

)

select
    report_group,
    country_type,
    geographical_group,
    case_count,

    sum(case_count) over (
        partition by report_group, country_type
    ) as total_group_cases,

    round(
        safe_divide(
            case_count,
            sum(case_count) over (
                partition by report_group, country_type
            )
        ) * 100,
        2
    ) as country_share

from country_counts

order by
    report_group,
    country_type,
    case_count desc