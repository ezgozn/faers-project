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

dyspepsia_cases as (

    select distinct
        primary_id,
        quarter

    from {{ ref('int_FAERS__indi') }}

    where upper(trim(indi_pt)) = 'DYSPEPSIA'

)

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

    safe_divide(
        count(distinct case
            when c.primary_id is not null
            then g.case_id
        end),
        count(distinct g.case_id)
    ) * 100 as cancer_share

from gastro_cases g

left join cancer_cases c
    on g.primary_id = c.primary_id
    and g.quarter = c.quarter

left join dyspepsia_cases d
    on g.primary_id = d.primary_id
    and g.quarter = d.quarter

group by
    g.report_year,
    g.report_quarter

order by
    g.report_year,
    g.report_quarter