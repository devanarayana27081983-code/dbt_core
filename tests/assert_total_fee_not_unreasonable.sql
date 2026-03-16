-- tests/assert_total_fee_not_unreasonable.sql
-- dbt-core 1.11.7
-- Singular test: combined management + performance fee must not exceed 30%.

select
    portfolio_id,
    management_fee_pct,
    performance_fee_pct,
    round(management_fee_pct + performance_fee_pct, 4) as total_fee_pct
from {{ ref('stg_aum_orders') }}
where
    management_fee_pct  is not null
    and performance_fee_pct is not null
    and (management_fee_pct + performance_fee_pct) > {{ var('max_total_fee', 30.0) }}
