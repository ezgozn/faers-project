{{ config(
    materialized='table',
    cluster_by=['reporting_year', 'outcome_code', 'case_id']
) }}

SELECT
    s.case_id,
    s.quarter_year AS reporting_year,
    o.outcome_code,
    o.outcome_name

FROM {{ ref('mart_serious_outcomes') }} AS s

CROSS JOIN UNNEST([
    STRUCT(
        'DE' AS outcome_code,
        'Death' AS outcome_name,
        s.has_death AS is_reported
    ),

    STRUCT(
        'HO',
        'Hospitalization',
        s.has_hospitalization
    ),

    STRUCT(
        'LT',
        'Life-Threatening',
        s.has_life_threatening
    ),

    STRUCT(
        'DS',
        'Disability',
        s.has_disability
    ),

    STRUCT(
        'CA',
        'Congenital Anomaly',
        s.has_congenital_anomaly
    ),

    STRUCT(
        'RI',
        'Required Intervention',
        s.has_required_intervention
    ),

    STRUCT(
        'OT',
        'Other Serious',
        s.has_other_serious
    )

]) AS o

WHERE o.is_reported = TRUE