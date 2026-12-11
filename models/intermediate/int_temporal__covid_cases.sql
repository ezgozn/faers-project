with cases as (

    select
        case_id,
        primary_id,
        quarter,
        report_year,
        report_quarter,
        report_month,
        covid_period

    from {{ ref('int_temporal__cases') }}

),

covid_terms as (

    select distinct
        upper(trim(term)) as term

    from {{ ref('stg_FAERS__pt_category_mapping') }}

    where category = 'COVID-19'

),

covid_indications as (

    select distinct
        i.primary_id,
        i.quarter

    from {{ ref('int_FAERS__indi') }} i

    inner join covid_terms t
        on upper(trim(i.indi_pt)) = t.term

),

covid_reactions as (

    select distinct
        r.primary_id,
        r.quarter

    from {{ ref('int_FAERS__reac') }} r

    inner join covid_terms t
        on upper(trim(r.pt)) = t.term

),

covid_drugs as (

    select distinct
        primary_id,
        quarter

    from {{ ref('int_FAERS__drug') }}

    where regexp_contains(
        upper(drug_name),
        r'COMIRNATY|SPIKEVAX|VAXZEVRIA|NUVAXOVID|COVISHIELD|CORONAVAC|COVAXIN'
    )

    or upper(active_ingredient) in (
        'TOZINAMERAN',
        'ELASOMERAN',
        'CX-024414',
        'CX-046684',
        'AZD-1222',
        'AD26.COV2.S'
    )

    or (
        upper(drug_name) like '%COVID%'
        and regexp_contains(
            upper(drug_name),
            r'VACC|BOOSTER|IMMUNIS|IMMUNIZ|CONVALESCENT PLASMA'
        )
    )

    or upper(active_ingredient) in (
        'COVID-19 VACCINE',
        'COVID-19 VACCINE NOS',
        'COVID-19 CONVALESCENT PLASMA'
    )

),

covid_flags as (

    select
        c.*,

        i.primary_id is not null as is_covid_indication,
        r.primary_id is not null as is_covid_reaction,
        d.primary_id is not null as is_covid_drug

    from cases c

    left join covid_indications i
        on c.primary_id = i.primary_id
        and c.quarter = i.quarter

    left join covid_reactions r
        on c.primary_id = r.primary_id
        and c.quarter = r.quarter

    left join covid_drugs d
        on c.primary_id = d.primary_id
        and c.quarter = d.quarter

)

select
    *,

    (
        is_covid_indication
        or is_covid_reaction
        or is_covid_drug
    ) as is_covid_related

from covid_flags