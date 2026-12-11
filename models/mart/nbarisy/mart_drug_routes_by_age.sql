{{ config(materialized='table') }}

-- Mart 3/4: yaş gruplarına göre uygulama yolu ve karmaşık dozaj.
-- Grain: 1 satır / (age_group, sex, route_category, complex_dose_status, is_serious).
-- int_drug_routes vaka x yol grain'indedir; burada vaka başına tek satıra indirilir. Birden fazla yolu olan vaka
-- 'Multiple Routes' olur. Yol bazlı sayımlar için route_*_case_count kolonları kullanılır (birbiriyle toplanmaz).
-- Karmaşık doz: vakanın şüpheli ilaç yollarından herhangi biri 'Complex' ise 'Complex'.

with route_case as (

    select
        primary_id,
        if(count(*) > 1, 'Multiple Routes', any_value(route_group)) as route_category,
        if(logical_or(complex_dose_status = 'Complex'), 'Complex', 'Simple/Numeric') as complex_dose_status,
        logical_or(route_group = 'Oral') as has_oral,
        logical_or(route_group = 'Parenteral (IV/SC/IM)') as has_parenteral,
        logical_or(route_group = 'Topikal/Inhalasyon/Diğer') as has_topical_other,
        logical_or(route_group = 'Unknown') as has_unknown_route
    from {{ ref('int_drug_routes') }}
    group by primary_id

),

case_level as (

    select
        v.primary_id,
        coalesce(a.age_group, 'Unknown') as age_group,
        coalesce(a.sex_group, 'OTHER_UNKNOWN') as sex,
        coalesce(r.route_category, 'No suspect drug') as route_category,
        coalesce(r.complex_dose_status, 'No suspect drug') as complex_dose_status,
        v.is_death or v.is_life_threatening or v.is_hospitalization or v.is_disability as is_serious,
        coalesce(s.has_drug_interaction, false) as has_drug_interaction,
        coalesce(r.has_oral, false) as has_oral,
        coalesce(r.has_parenteral, false) as has_parenteral,
        coalesce(r.has_topical_other, false) as has_topical_other,
        coalesce(r.has_unknown_route, false) as has_unknown_route
    from {{ ref('int_case_versions') }} as v
    left join route_case as r
        on v.primary_id = r.primary_id
    left join {{ ref('int_age_sex') }} as a
        on v.primary_id = a.primary_id
    left join {{ ref('int_drug_signals') }} as s
        on v.primary_id = s.primary_id

)

select
    age_group,
    sex,
    route_category,
    complex_dose_status,
    is_serious,
    count(distinct primary_id) as case_count,
    countif(complex_dose_status = 'Complex') as complex_dose_case_count,
    countif(has_drug_interaction) as drug_interaction_case_count,
    countif(has_oral) as route_oral_case_count,
    countif(has_parenteral) as route_parenteral_case_count,
    countif(has_topical_other) as route_topical_other_case_count,
    countif(has_unknown_route) as route_unknown_case_count
from case_level
group by 1, 2, 3, 4, 5
