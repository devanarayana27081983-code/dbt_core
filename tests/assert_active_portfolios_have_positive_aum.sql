-- tests/assert_active_portfolios_have_positive_aum.sql
-- dbt-core 1.11.7
-- Singular test: Active portfolios must have AUM > 0.

select
    portfolio_id,
    client_id,
    status,
    aum_usd
from {{ ref('stg_aum_orders') }}
where
    status = 'Active'
    and (aum_usd is null or aum_usd <= 0)
