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
        {{ clean_text('i_f_code') }} AS report_type_code,

        SAFE.PARSE_DATE('%Y%m%d', CAST(event_dt AS STRING)) as adverse_event_date,
        SAFE.PARSE_DATE('%Y%m%d', CAST(rept_dt AS STRING)) as report_sent_date,
        SAFE.PARSE_DATE('%Y%m%d', CAST(init_fda_dt AS STRING)) as initial_fda_receipt_date,

        {{ clean_text('rept_cod') }} as report_submission_type,
        {{ clean_text('mfr_sndr') }} as manufacturer_sender_name,

        safe_cast(age as float64) as age,
        {{ clean_text('age_cod') }} as age_unit,
        case upper(trim(age_cod))
            when 'YR'  then safe_cast(age as float64)
            when 'MON' then Round(safe_cast(age as float64) / 12, 2)
            when 'WK'  then Round(safe_cast(age as float64) / 52.18, 2)
            when 'DY'  then Round(safe_cast(age as float64) / 365.25, 2)
            when 'HR'  then Round(safe_cast(age as float64) / 8766, 2)
            when 'DEC' then Round(safe_cast(age as float64) * 10, 2)
            else null
        end as age_years,
        
        {{ clean_text('age_grp') }} as age_group,
        {{ clean_text('sex') }} as sex,
        e_sub as electronic_submission_flag,
       
        safe_cast(wt as float64) as reporter_weight,
        {{ clean_text('wt_cod') }} as weight_unit,
        case upper(trim(wt_cod))
            when 'KG'  then Round(safe_cast(wt as float64), 2)
            when 'LBS' then Round(safe_cast(wt as float64) * 0.45359237, 2)
            when 'GMS' then Round(safe_cast(wt as float64) / 1000, 2)
            else null
        end as weight_kg,
        
        {{ clean_text('to_mfr') }} as notified_manufacturer_flag,
        {{ clean_text('occp_cod') }} as reporter_occupation_code,
        {{ clean_text('reporter_country') }} as reporter_country,
        {{ clean_text('occr_country') }} as event_occurrence_country

    from source

)

select * from renamed