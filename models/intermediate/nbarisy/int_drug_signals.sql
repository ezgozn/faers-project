-- Vaka bazlı ilaç sinyalleri: ilaç sayıları, polifarmasi bandı, etkileşim ve dechallenge / rechallenge bayrakları.
-- Grain: 1 satır / tekilleştirilmiş son versiyon vaka (primary_id).
-- Sonuç bayrakları burada yok; int_case_versions ile primary_id üzerinden join edilir.
-- İlaç sayıları int_elderly_cases ile aynı tekilleştirmeyi kullanır: COUNT(DISTINCT COALESCE(active_ingredient,
-- drug_name)). Tekrar eden drug_seq satırları sayımı şişirmez ve n_total_drugs ile polypharmacy_band tutarlıdır.
-- Aynı ilaç hem şüpheli hem eşzamanlı bildirilmişse iki rolde de sayılır.

with demo_case as (

    select
        primary_id,
        quarter
    from {{ ref('stg_FAERS__demo') }}
    where primary_id is not null
      and case_id is not null
    qualify row_number() over (
        partition by case_id
        order by safe_cast(case_version as int64) desc, quarter desc, primary_id desc
    ) = 1

),

drug_case as (

    select
        d.primary_id,
        count(distinct coalesce(d.active_ingredient, d.drug_name)) as n_total_drugs,
        count(distinct if(d.drug_role_code in ('PS', 'SS'),
            coalesce(d.active_ingredient, d.drug_name), null)) as n_suspect_drugs,
        count(distinct if(d.drug_role_code = 'C',
            coalesce(d.active_ingredient, d.drug_name), null)) as n_concomitant_drugs,
        logical_or(d.drug_role_code = 'I') as has_drug_interaction,
        logical_or(d.drug_role_code in ('PS', 'SS')
            and upper(trim(d.dechallenge_outcome)) in ('Y', 'N')) as has_valid_dechal,
        logical_or(d.drug_role_code in ('PS', 'SS')
            and upper(trim(d.dechallenge_outcome)) = 'Y') as has_positive_dechal,
        logical_or(d.drug_role_code in ('PS', 'SS')
            and upper(trim(d.rechallenge_outcome)) in ('Y', 'N')) as has_valid_rechal,
        logical_or(d.drug_role_code in ('PS', 'SS')
            and upper(trim(d.rechallenge_outcome)) = 'Y') as has_positive_rechal
    from {{ ref('stg_FAERS__drug') }} as d
    inner join demo_case as c
        on d.primary_id = c.primary_id
       and d.quarter = c.quarter
    group by d.primary_id

)

select
    c.primary_id,
    coalesce(d.n_total_drugs, 0) as n_total_drugs,
    coalesce(d.n_suspect_drugs, 0) as n_suspect_drugs,
    coalesce(d.n_concomitant_drugs, 0) as n_concomitant_drugs,
    case
        when coalesce(d.n_total_drugs, 0) = 0 then 'No drug record'
        when d.n_total_drugs = 1              then '1'
        when d.n_total_drugs <= 4             then '2-4'
        when d.n_total_drugs <= 9             then '5-9'
        else                                          '10+'
    end as polypharmacy_band,
    coalesce(d.has_drug_interaction, false) as has_drug_interaction,
    coalesce(d.has_valid_dechal, false) as has_valid_dechal,
    coalesce(d.has_positive_dechal, false) as has_positive_dechal,
    coalesce(d.has_valid_rechal, false) as has_valid_rechal,
    coalesce(d.has_positive_rechal, false) as has_positive_rechal
from demo_case as c
left join drug_case as d
    on c.primary_id = d.primary_id
