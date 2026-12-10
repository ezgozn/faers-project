-- Vaka bazlı coğrafya: olay ve bildirimci ülkesi, bölge grubu, US ve sınır ötesi bayrakları.
-- Grain: 1 satır / tekilleştirilmiş son versiyon vaka (primary_id).
-- Boş, 2 harfli olmayan ('COUNTRY NOT SPECIFIED', 'A1') ve kullanıcı tanımlı (QU, QW, QZ, XA, XE, XG, XW)
-- kodlar 'Unknown'. Türkiye (TR) 'Middle East & Africa', Antarktika (AQ) 'Other' grubundadır.

with demo_case as (

    select
        primary_id,
        upper(trim(event_occurrence_country)) as event_raw,
        upper(trim(reporter_country)) as reporter_raw
    from {{ ref('stg_FAERS__demo') }}
    where primary_id is not null
      and case_id is not null
    qualify row_number() over (
        partition by case_id
        order by safe_cast(case_version as int64) desc, quarter desc, primary_id desc
    ) = 1

),

cleaned as (

    select
        primary_id,
        case
            when regexp_contains(event_raw, r'^[A-Z]{2}$')
             and event_raw not in ('QU', 'QW', 'QZ', 'XA', 'XE', 'XG', 'XW') then event_raw
            else 'Unknown'
        end as event_country,
        case
            when regexp_contains(reporter_raw, r'^[A-Z]{2}$')
             and reporter_raw not in ('QU', 'QW', 'QZ', 'XA', 'XE', 'XG', 'XW') then reporter_raw
            else 'Unknown'
        end as reporter_country
    from demo_case

),

based as (

    select
        *,
        if(event_country = 'Unknown', reporter_country, event_country) as region_country
    from cleaned

)

select
    primary_id,
    event_country,
    reporter_country,
    case
        when region_country in (
            'US', 'CA', 'MX', 'PR', 'GT', 'HN', 'NI', 'SV', 'CR', 'PA', 'BZ', 'DO', 'JM', 'TT', 'CU', 'HT', 'BS',
            'BB', 'GD', 'LC', 'VC', 'KN', 'DM', 'AG', 'AI', 'AW', 'BM', 'CW', 'KY', 'TC', 'VG', 'VI', 'MS', 'SX',
            'BL', 'MF', 'GP', 'MQ', 'AN', 'BQ', 'GL'
        ) then 'North America'
        when region_country in (
            'EU', 'AD', 'AL', 'AT', 'AX', 'BA', 'BE', 'BG', 'BY', 'CH', 'CY', 'CZ', 'DE', 'DK', 'EE', 'ES', 'FI',
            'FO', 'FR', 'GB', 'GG', 'GI', 'GR', 'HR', 'HU', 'IE', 'IM', 'IS', 'IT', 'JE', 'LI', 'LT', 'LU', 'LV',
            'MC', 'MD', 'ME', 'MK', 'MT', 'NL', 'NO', 'PL', 'PT', 'RO', 'RS', 'RU', 'SE', 'SI', 'SK', 'SM', 'UA',
            'VA', 'XI', 'XK'
        ) then 'Europe'
        when region_country in (
            'AF', 'AM', 'AZ', 'BD', 'BN', 'BT', 'CN', 'GE', 'HK', 'ID', 'IN', 'IO', 'JP', 'KG', 'KH', 'KP', 'KR',
            'KZ', 'LA', 'LK', 'MM', 'MN', 'MO', 'MV', 'MY', 'NP', 'PH', 'PK', 'SG', 'TH', 'TJ', 'TL', 'TM', 'TW',
            'UZ', 'VN'
        ) then 'Asia'
        when region_country in (
            'AR', 'BO', 'BR', 'CL', 'CO', 'EC', 'FK', 'GF', 'GY', 'PE', 'PY', 'SR', 'UY', 'VE'
        ) then 'South America'
        when region_country in (
            'AU', 'NZ', 'FJ', 'PG', 'SB', 'VU', 'WS', 'TO', 'PF', 'NC', 'GU', 'AS', 'MP', 'FM', 'KI', 'NR', 'PN',
            'CK', 'NF', 'TK', 'TV', 'WF', 'UM', 'CX', 'CC'
        ) then 'Oceania'
        when region_country in (
            'AE', 'BH', 'IL', 'IQ', 'IR', 'JO', 'KW', 'LB', 'OM', 'PS', 'QA', 'SA', 'SY', 'TR', 'YE',
            'AO', 'BF', 'BI', 'BJ', 'BW', 'CD', 'CF', 'CG', 'CI', 'CM', 'CV', 'DJ', 'DZ', 'EG', 'ER', 'ET', 'GA',
            'GH', 'GM', 'GN', 'GQ', 'GW', 'KE', 'KM', 'LR', 'LS', 'LY', 'MA', 'MG', 'ML', 'MR', 'MU', 'MW', 'MZ',
            'NA', 'NE', 'NG', 'RE', 'RW', 'SC', 'SD', 'SH', 'SL', 'SN', 'SO', 'SS', 'SZ', 'TD', 'TG', 'TN', 'TZ',
            'UG', 'YT', 'ZA', 'ZM', 'ZW'
        ) then 'Middle East & Africa'
        when region_country = 'AQ' then 'Other'
        else 'Unknown'
    end as region_group,
    coalesce(event_country = 'US' or reporter_country = 'US', false) as is_us_report,
    coalesce(event_country != 'Unknown'
        and reporter_country != 'Unknown'
        and event_country != reporter_country, false) as is_cross_border
from based
