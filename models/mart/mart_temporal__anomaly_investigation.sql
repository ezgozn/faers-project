{{ config(materialized='table') }}

with gastro_cases as (

    select distinct
        case_id,
        primary_id,
        quarter,
        report_year,
        report_quarter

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
        primary_id,
        quarter

    from dyspepsia_drugs

),

ranitidine_cases as (

    select distinct
        i.primary_id,
        i.quarter

    from dyspepsia_drugs i

    inner join {{ ref('int_FAERS__drug') }} d
        on i.primary_id = d.primary_id
        and i.quarter = d.quarter
        and i.drug_seq = d.drug_sequence_number

    where d.drug_role_code in ('PS', 'SS')

        and upper(trim(d.active_ingredient)) in (
            'RANITIDINE',
            'RANITIDINE HYDROCHLORIDE'
        )

),

quarterly_counts as (

    select
        g.report_year,
        g.report_quarter,

        count(distinct g.case_id) as gastro_cases,

        count(distinct case
            when c.primary_id is not null
            then g.case_id
        end) as gastro_cancer_cases,

        count(distinct case
            when c.primary_id is not null
                and d.primary_id is not null
            then g.case_id
        end) as gastro_cancer_dyspepsia_cases,

        count(distinct case
            when c.primary_id is not null
                and d.primary_id is not null
                and r.primary_id is not null
            then g.case_id
        end) as ranitidine_cases

    from gastro_cases g

    left join cancer_cases c
        on g.primary_id = c.primary_id
        and g.quarter = c.quarter

    left join dyspepsia_cases d
        on g.primary_id = d.primary_id
        and g.quarter = d.quarter

    left join ranitidine_cases r
        on g.primary_id = r.primary_id
        and g.quarter = r.quarter

    group by
        g.report_year,
        g.report_quarter

),

quarterly_metrics as (

    select
        report_year,
        report_quarter,

        concat(
            cast(report_year as string),
            ' Q',
            cast(report_quarter as string)
        ) as quarter_label,

        report_year * 10
            + report_quarter as quarter_sort_order,

        gastro_cases,
        gastro_cancer_cases,
        gastro_cancer_dyspepsia_cases,
        ranitidine_cases,

        safe_divide(
            gastro_cancer_cases,
            gastro_cases
        ) * 100 as cancer_share,

        safe_divide(
            gastro_cancer_dyspepsia_cases,
            gastro_cancer_cases
        ) * 100 as dyspepsia_share,

        safe_divide(
            ranitidine_cases,
            gastro_cancer_dyspepsia_cases
        ) * 100 as ranitidine_share

    from quarterly_counts

),

period_totals as (

    select
        sum(gastro_cancer_cases)
            as period_gastro_cancer_cases,

        sum(gastro_cancer_dyspepsia_cases)
            as period_dyspepsia_cases,

        sum(ranitidine_cases)
            as period_ranitidine_cases,

        max(cancer_share)
            as peak_cancer_share

    from quarterly_metrics

)

select
    q.*,

    p.period_gastro_cancer_cases,
    p.period_dyspepsia_cases,
    p.period_ranitidine_cases,

    safe_divide(
        p.period_dyspepsia_cases,
        p.period_gastro_cancer_cases
    ) * 100 as period_dyspepsia_share,

    safe_divide(
        p.period_ranitidine_cases,
        p.period_dyspepsia_cases
    ) * 100 as period_ranitidine_share,

    q.cancer_share = p.peak_cancer_share
        as is_peak_quarter

from quarterly_metrics q

cross join period_totals p