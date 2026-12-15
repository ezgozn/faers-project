{{ config(materialized='view') }}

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
        t.case_id,
        t.primary_id,
        t.quarter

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

case_profile as (

    select
        c.case_id,
        c.primary_id,
        c.quarter,
        c.report_year,
        c.report_quarter,
        c.covid_period,

        r.case_id is not null
            as is_ranitidine_anomaly,

        case
            when r.case_id is not null
                then 'Ranitidine Anomaly Group'
            else 'Other COVID Reports'
        end as report_group,

        coalesce(
            nullif(
                upper(trim(d.reporter_occupation_code)),
                ''
            ),
            'UNKNOWN'
        ) as reporter_code,

        d.adverse_event_date,
        d.initial_fda_receipt_date,

        upper(trim(d.event_occurrence_country))
            as event_country,

        upper(trim(d.reporter_country))
            as reporter_country,

        case
            when d.adverse_event_date is null
                then 'Missing'

            when d.adverse_event_date < date '1900-01-01'
                then 'Invalid'

            when d.adverse_event_date >
                d.initial_fda_receipt_date
                then 'Invalid'

            else 'Valid'
        end as event_date_status

    from {{ ref('int_temporal__cases') }} c

    inner join {{ ref('int_FAERS__demo') }} d
        on c.primary_id = d.primary_id
        and c.quarter = d.quarter

    left join ranitidine_cases r
        on c.primary_id = r.primary_id
        and c.quarter = r.quarter

    where c.covid_period = 'COVID'

)

select
    *,

    case
        when event_date_status = 'Valid'
            then date_diff(
                initial_fda_receipt_date,
                adverse_event_date,
                day
            )
    end as reporting_delay_days

from case_profile