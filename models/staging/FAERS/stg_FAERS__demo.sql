with 

source as (

    select * from {{ source('FAERS', 'demo') }}

),

renamed as (

    select
        quarter,
        primaryid as primary_id,
        caseid as case_id,
        caseversion,
        i_f_code,
        event_dt,
        mfr_dt,
        init_fda_dt,
        fda_dt,
        rept_cod,
        auth_num,
        mfr_num,
        mfr_sndr,
        lit_ref,
        age,
        age_cod,
        age_grp,
        sex,
        e_sub,
        wt,
        wt_cod,
        rept_dt,
        to_mfr,
        occp_cod,
        reporter_country,
        occr_country

    from source

)

select * from renamed