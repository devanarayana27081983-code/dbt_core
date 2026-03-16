-- models/marts/mart_aum_orders_clean.sql
-- dbt-core 1.11.7 | dbt-snowflake 1.11.3
--
-- Purpose: Trusted mart — PASS records only for downstream consumption.

{{
  config(
    materialized = 'table',
    tags         = ['marts', 'aum'],
    post_hook    = [
      "comment on table {{ this }} is 'Clean AUM orders (DQ PASS only). Built by dbt {{ dbt_version }} at {{ run_started_at }}.'"
    ]
  )
}}

select
    -- Identifiers
    portfolio_id,
    client_id,
    client_name,
    client_tier,
    relationship_manager,

    -- Portfolio metadata
    custodian,
    geography,
    currency,
    asset_class,
    risk_profile,
    benchmark,
    status,

    -- Financials
    aum_usd,
    aum_tier,
    nav_per_unit,
    ytd_return_pct,
    inception_return_pct,
    management_fee_pct,
    performance_fee_pct,
    annual_mgmt_fee_usd,
    total_fee_pct,

    -- Dates
    inception_date,
    inception_year,
    inception_month,
    last_review_date,
    days_inception_to_review,
    portfolio_age_years,

    -- DQ metadata
    dq_total_flags,
    dq_quality_label,
    _loaded_at

from {{ ref('int_aum_orders_enriched') }}

where dq_quality_label = 'PASS'
