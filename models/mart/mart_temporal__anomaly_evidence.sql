{{ config(materialized='table') }}

with group_counts as (

    select
        report_group,

        count(*) as total_cases,

        countif(reporter_code = 'LW')
            as lawyer_cases,

        countif(event_date_status = 'Valid')
            as valid_event_date_cases,

        countif(event_date_status = 'Missing')
            as missing_event_date_cases,

        countif(event_date_status = 'Invalid')
            as invalid_event_date_cases,

        countif(
            event_date_status = 'Valid'
            and adverse_event_date < date '2020-01-01'
        ) as pre_covid_event_cases,

        countif(event_country = 'US')
            as us_event_cases,

        avg(reporting_delay_days) / 365.25
            as avg_reporting_delay_years,

        approx_quantiles(
            reporting_delay_days, 100
        )[safe_offset(50)] / 365.25
            as median_reporting_delay_years

    from {{ ref('int_temporal__anomaly_cases') }}

    group by report_group

),

group_metrics as (

    select
        *,

        safe_divide(lawyer_cases, total_cases) * 100
            as lawyer_share,

        safe_divide(valid_event_date_cases, total_cases) * 100
            as valid_event_date_share,

        safe_divide(pre_covid_event_cases, valid_event_date_cases) * 100
            as pre_covid_event_share,

        safe_divide(us_event_cases, total_cases) * 100
            as us_event_share

    from group_counts

),

baseline as (

    select
        lawyer_share as baseline_lawyer_share

    from group_metrics

    where report_group = 'Other COVID Reports'

)

select
    g.*,

    b.baseline_lawyer_share,

    safe_divide(
        g.lawyer_share,
        b.baseline_lawyer_share
    ) as lawyer_share_ratio,

    g.lawyer_share - b.baseline_lawyer_share
        as lawyer_share_deviation_pp,

    case
        when g.report_group = 'Ranitidine Anomaly Group'
            then 1
        else 2
    end as report_group_sort_order

from group_metrics g

cross join baseline b