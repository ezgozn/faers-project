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
        {{ clean_text('role_cod') }} as drug_role_code,
        {{ clean_name('drugname') }} as drug_name,
        {{ normalize_ingredient(clean_name('prod_ai')) }} as active_ingredient,
        {{ clean_name('prod_ai') }} as active_ingredient_raw,
        val_vbm as drug_name_source_code,
        {{ clean_text('route') }} as administration_route,
        dose_vbm as verbatim_dose_text,
        cum_dose_chr as cumulative_dose,
        {{ clean_text('cum_dose_unit') }} as cumulative_dose_unit,
        {{ clean_text('dechal') }} as dechallenge_outcome,
        {{ clean_text('rechal') }} as rechallenge_outcome,
        exp_dt as drug_expiration_date,
        safe_cast(dose_amt as float64) as dose_amount,
        {{ clean_text('dose_unit') }} as dose_unit,
        {{ clean_text('dose_form') }} as dosage_form,
        {{ clean_text('dose_freq') }} as dose_frequency,
        case upper(trim(dose_unit))
            when 'MG' then safe_cast(dose_amt as float64)
            when 'G' then safe_cast(dose_amt as float64) * 1000
            when 'MCG' then safe_cast(dose_amt as float64) / 1000
            else null
        end as dose_mg

    from source

)

select * from renamed