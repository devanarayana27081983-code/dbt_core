-- models/marts/mart_aum_dq_failures.sql
-- dbt-core 1.11.7 | dbt-snowflake 1.11.3
--
-- Purpose: All WARNING + FAIL records with every flag column set,
--          ordered by worst offenders first. Used for data remediation.

{{
  config(
    materialized = 'table',
    tags         = ['marts', 'aum', 'dq_report']
  )
}}

select
    portfolio_id,
    client_id,
    client_name,
    status,
    asset_class,
    client_tier,
    risk_profile,
    currency,
    aum_usd,
    management_fee_pct,
    performance_fee_pct,
    inception_date,
    last_review_date,

    -- Summary
    dq_quality_label,
    dq_total_flags,

    -- Null flags
    dq_null_portfolio_id,
    dq_null_client_id,
    dq_null_aum,
    dq_null_inception_date,
    dq_null_review_date,
    dq_null_status,

    -- Range flags
    dq_non_positive_aum,
    dq_non_positive_nav,
    dq_negative_mgmt_fee,
    dq_mgmt_fee_too_high,
    dq_perf_fee_too_high,
    dq_ytd_below_neg100,

    -- Date flags
    dq_review_before_inception,
    dq_future_inception_date,

    -- Format flags
    dq_bad_portfolio_id_fmt,
    dq_bad_client_id_fmt,
    dq_bad_currency_len,

    -- Category flags
    dq_invalid_status,
    dq_invalid_asset_class,
    dq_invalid_risk_profile,
    dq_invalid_client_tier,

    _loaded_at

from {{ ref('int_aum_orders_enriched') }}

where dq_quality_label in ('WARNING', 'FAIL')

order by dq_total_flags desc, portfolio_id
