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

reporting_dates as (

    select
        c.case_id,

        case
            when r.case_id is not null
                then 'Ranitidine Anomaly Group'
            else 'Other COVID Reports'
        end as report_group,

        d.adverse_event_date,
        d.initial_fda_receipt_date,

        case
            when d.adverse_event_date is null
                then 'Missing'

            when d.adverse_event_date < date '1900-01-01'
                then 'Invalid'

            when d.adverse_event_date > d.initial_fda_receipt_date
                then 'Invalid'

            else 'Valid'
        end as event_date_status

    from {{ ref('int_temporal__cases') }} c

    inner join {{ ref('int_FAERS__demo') }} d
        on c.primary_id = d.primary_id
        and c.quarter = d.quarter

    left join ranitidine_cases r
        on c.case_id = r.case_id

    where c.covid_period = 'COVID'

),

reporting_delays as (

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

    from reporting_dates

)

select
    report_group,

    count(*) as total_cases,

    countif(event_date_status = 'Missing')
        as missing_event_date_cases,

    countif(event_date_status = 'Invalid')
        as invalid_event_date_cases,

    countif(event_date_status = 'Valid')
        as valid_event_date_cases,

    round(
        safe_divide(
            countif(event_date_status = 'Missing'),
            count(*)
        ) * 100,
        2
    ) as missing_event_date_share,

    round(
        safe_divide(
            countif(event_date_status = 'Invalid'),
            count(*)
        ) * 100,
        2
    ) as invalid_event_date_share,

    round(
        safe_divide(
            countif(event_date_status = 'Valid'),
            count(*)
        ) * 100,
        2
    ) as valid_event_date_share,

    countif(
        event_date_status = 'Valid'
        and adverse_event_date < date '2020-01-01'
    ) as pre_covid_event_cases,

    round(
        safe_divide(
            countif(
                event_date_status = 'Valid'
                and adverse_event_date < date '2020-01-01'
            ),
            countif(event_date_status = 'Valid')
        ) * 100,
        2
    ) as pre_covid_event_share,

    round(
        avg(reporting_delay_days) / 365.25,
        2
    ) as avg_reporting_delay_years,

    round(
        approx_quantiles(
            reporting_delay_days, 100
        )[safe_offset(50)] / 365.25,
        2
    ) as median_reporting_delay_years,

    round(
        safe_divide(
            countif(
                event_date_status = 'Valid'
                and initial_fda_receipt_date >=
                    date_add(adverse_event_date, interval 1 year)
            ),
            countif(event_date_status = 'Valid')
        ) * 100,
        2
    ) as delay_1_year_or_more_share,

    round(
        safe_divide(
            countif(
                event_date_status = 'Valid'
                and initial_fda_receipt_date >=
                    date_add(adverse_event_date, interval 5 year)
            ),
            countif(event_date_status = 'Valid')
        ) * 100,
        2
    ) as delay_5_years_or_more_share

from reporting_delays

group by report_group

order by report_group