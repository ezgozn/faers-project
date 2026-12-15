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
        c.report_year,
        c.report_quarter,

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

quarterly_counts as (

    select
        report_year,
        report_quarter,
        report_group,

        count(distinct case_id) as total_cases,

        count(distinct case
            when reporter_code = 'LW'
                then case_id
        end) as lawyer_cases,

        count(distinct case
            when reporter_code = 'MD'
                then case_id
        end) as physician_cases,

        count(distinct case
            when reporter_code in ('CN', 'C')
                then case_id
        end) as consumer_cases,

        count(distinct case
            when reporter_code not in (
                'LW', 'MD', 'CN', 'C'
            )
                then case_id
        end) as other_reporter_cases

    from reporter_profile

    group by
        report_year,
        report_quarter,
        report_group

)

select
    report_year,
    report_quarter,

    concat(
        cast(report_year as string),
        ' Q',
        cast(report_quarter as string)
    ) as quarter_label,

    report_year * 10 + report_quarter
        as quarter_sort_order,

    report_group,
    total_cases,
    lawyer_cases,
    physician_cases,
    consumer_cases,
    other_reporter_cases,

    round(
        safe_divide(lawyer_cases, total_cases) * 100,
        2
    ) as lawyer_share,

    round(
        safe_divide(physician_cases, total_cases) * 100,
        2
    ) as physician_share,

    round(
        safe_divide(consumer_cases, total_cases) * 100,
        2
    ) as consumer_share,

    round(
        safe_divide(other_reporter_cases, total_cases) * 100,
        2
    ) as other_reporter_share

from quarterly_counts

order by
    quarter_sort_order,
    report_group