with 

source as (

    select * from {{ source('FAERS', 'demo') }}

),

renamed as (

    select
        quarter,
        primaryid as primary_id,
        caseid as case_id,
        caseversion as case_version ,
        i_f_code as report_type_code,
        event_dt as adverse_event_date,
        mfr_dt as manufacturer_receipt_date,
        init_fda_dt as initial_fda_receipt_date,
        fda_dt as latest_fda_receipt_date,
        rept_cod as report_submission_type,
        auth_num as authority_report_number,
        mfr_num as manufacturer_report_number,
        mfr_sndr as manufacturer_sender_name,
        lit_ref as literature_reference,
        age,
        age_cod as age_unit,
        age_grp as age_group,
        sex,
        e_sub as electronic_submission_flag,
        wt as reporter_weight,
        wt_cod as weight_unit,
        rept_dt as report_sent_date,
        to_mfr as notified_manufacturer_flag,
        occp_cod as reporter_occupation_code,
        reporter_country,
        occr_country as event_occurrence_country

    from source

)

select * from renamed