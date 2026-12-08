with 

source as (

    select * from {{ source('FAERS', 'drug') }}

),

renamed as (

    select
        quarter,
        primaryid as primary_id,
        caseid as case_id,
        SAFE_CAST(drug_seq AS INT64) as drug_sequence_number,
        role_cod as drug_role_code,
        drugname as drug_name,
        prod_ai as active_ingredient,
        val_vbm as drug_name_source_code,
        route as administration_route,
        dose_vbm as verbatim_dose_text,
        cum_dose_chr as cumulative_dose,
        cum_dose_unit as cumulative_dose_unit,
        dechal as dechallenge_outcome,
        rechal as rechallenge_outcome,
        lot_num as drug_lot_number,
        exp_dt as drug_expiration_date,
        nda_num as fda_application_number,
        dose_amt as dose_amount,
        dose_unit as dose_unit,
        dose_form as dosage_form,
        dose_freq as dose_frequency

    from source

)

select * from renamed