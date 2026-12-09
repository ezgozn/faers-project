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
        SAFE.PARSE_DATE('%Y%m%d', CAST(event_dt AS STRING)) as adverse_event_date,
        SAFE.PARSE_DATE('%Y%m%d', CAST(rept_dt AS STRING)) as report_sent_date,
        SAFE.PARSE_DATE('%Y%m%d', CAST(init_fda_dt AS STRING)) as initial_fda_receipt_date,
        rept_cod as report_submission_type,
        mfr_sndr as manufacturer_sender_name,

        safe_cast(age as float64) as age,
        age_cod as age_unit,
        case upper(trim(age_cod))
            when 'YR'  then safe_cast(age as float64)
            when 'MON' then Round(safe_cast(age as float64) / 12, 2)
            when 'WK'  then Round(safe_cast(age as float64) / 52.18, 2)
            when 'DY'  then Round(safe_cast(age as float64) / 365.25, 2)
            when 'HR'  then Round(safe_cast(age as float64) / 8766, 2)
            when 'DEC' then Round(safe_cast(age as float64) * 10, 2)
            else null
        end as age_years,
        
        age_grp as age_group,
        sex,
        e_sub as electronic_submission_flag,
       
        safe_cast(wt as float64) as reporter_weight,
        wt_cod as weight_unit,
        case upper(trim(wt_cod))
            when 'KG'  then Round(safe_cast(wt as float64), 2)
            when 'LBS' then Round(safe_cast(wt as float64) * 0.45359237, 2)
            when 'GMS' then Round(safe_cast(wt as float64) / 1000, 2)
            else null
        end as weight_kg,
        
        to_mfr as notified_manufacturer_flag,
        occp_cod as reporter_occupation_code,
        reporter_country,
        occr_country as event_occurrence_country

    from source

)

select * from renamed