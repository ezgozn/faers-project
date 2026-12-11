{{ config(materialized = 'table') }}

with ps as (

    select distinct
        primary_id,
        quarter,
        active_ingredient
    from {{ ref('int_FAERS__drug') }}
    where drug_role_code = 'PS'
      and active_ingredient is not null

),

reac as (

    select distinct
        primary_id,
        quarter,
        pt_category,
        pt_category_tr,
        pt_category_family,
        pt_category_group
    from {{ ref('int_FAERS__reac_categorized') }}

),

-- evren: PS ilacı ve en az bir semptomu olan raporlar
base as (

    select distinct
        p.primary_id,
        p.active_ingredient,
        r.pt_category,
        r.pt_category_tr,
        r.pt_category_family,
        r.pt_category_group
    from ps as p
    join reac as r
        on p.primary_id = r.primary_id
       and p.quarter    = r.quarter

),

n_total as (
    select count(distinct primary_id) as n from base
),

drug_n as (
    select active_ingredient, count(distinct primary_id) as drug_n
    from base group by 1
),

cat_n as (
    select pt_category, count(distinct primary_id) as cat_n
    from base group by 1
),

pair as (
    select
        active_ingredient, pt_category, pt_category_tr, pt_category_family, pt_category_group,
        count(distinct primary_id) as a
    from base
    group by 1, 2, 3, 4, 5
),

two_by_two as (

    select
        p.*,
        cast(dn.drug_n - p.a as float64)                     as b,
        cast(cn.cat_n  - p.a as float64)                     as c,
        cast(t.n - dn.drug_n - cn.cat_n + p.a as float64)    as d,
        dn.drug_n,
        cn.cat_n,
        t.n
    from pair as p
    join drug_n  as dn using (active_ingredient)
    join cat_n   as cn using (pt_category)
    cross join n_total as t

),

stats as (

    select
        *,
        safe_divide(a / (a + b), c / (c + d))                as prr,
        safe_divide(a * d, b * c)                            as ror,
        sqrt(safe_divide(1, a) + safe_divide(1, b)
           + safe_divide(1, c) + safe_divide(1, d))          as se_ln_ror,
        -- Yates düzeltmeli ki-kare
        safe_divide(
            n * pow(greatest(abs(a * d - b * c) - n / 2, 0), 2),
            (a + b) * (c + d) * (a + c) * (b + d)
        )                                                    as chi_square
    from two_by_two

)

select
    active_ingredient,
    pt_category AS reac_pt_category,
    pt_category_tr,
    pt_category_family,
    pt_category_group,
    cast(a as int64)                                         as report_count,
    drug_n                                                   as drug_report_count,
    cat_n                                                    as category_report_count,
    n                                                        as total_report_count,
    round(prr, 3)                                            as prr,
    round(ror, 3)                                            as ror,
    round(exp(ln(ror) - 1.96 * se_ln_ror), 3)                as ror_ci_lower,
    round(exp(ln(ror) + 1.96 * se_ln_ror), 3)                as ror_ci_upper,
    round(chi_square, 2)                                     as chi_square,
    (prr >= 2 and chi_square >= 4 and a >= 3)                as is_signal_prr,
    (exp(ln(ror) - 1.96 * se_ln_ror) > 1 and a >= 3)         as is_signal_ror
from stats