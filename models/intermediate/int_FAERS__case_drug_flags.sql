{{ config(
    materialized = 'table',
    cluster_by = ['primary_id']
) }}

-- 1 satır = 1 rapor: raporda hangi rollerde kaç ilaç var
select
    primary_id,
    quarter,
    count(distinct case when drug_role_code = 'PS' then active_ingredient end) as ps_drug_count,
    count(distinct active_ingredient) as drug_count,
    logical_or(drug_role_code in ('C', 'I')) as has_co_used_drug,
    logical_or(drug_role_code = 'I') as has_interacting_drug
from {{ ref('int_FAERS__drug') }}
group by primary_id, quarter