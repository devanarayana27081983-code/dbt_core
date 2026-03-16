-- models/intermediate/int_aum_orders_enriched.sql
-- dbt-core 1.11.7 | dbt-snowflake 1.11.3
--
-- Purpose: Add derived columns, AUM tiers, and 21 individual DQ flag columns.
--          Assigns each row a dq_quality_label: PASS | WARNING | FAIL.
-- Materialization: ephemeral (compiled inline; not persisted as a table/view)

{{
  config(
    materialized = 'ephemeral',
    tags         = ['intermediate', 'aum']
  )
}}

with staged as (

    select * from {{ ref('stg_aum_orders') }}

),

enriched as (

    select
        -- ── All staged columns ────────────────────────────────────────────────
        portfolio_id,
        client_id,
        client_name,
        client_tier,
        relationship_manager,
        custodian,
        geography,
        currency,
        asset_class,
        risk_profile,
        benchmark,
        status,
        aum_usd,
        nav_per_unit,
        ytd_return_pct,
        inception_return_pct,
        management_fee_pct,
        performance_fee_pct,
        inception_date,
        last_review_date,
        _loaded_at,

        -- ── Derived date columns ──────────────────────────────────────────────
        datediff('day',  inception_date, last_review_date)  as days_inception_to_review,
        datediff('year', inception_date, current_date())    as portfolio_age_years,
        year(inception_date)                                as inception_year,
        month(inception_date)                               as inception_month,

        -- ── Derived financial columns ─────────────────────────────────────────
        round(aum_usd * management_fee_pct / 100.0, 2)     as annual_mgmt_fee_usd,
        round(management_fee_pct + performance_fee_pct, 4) as total_fee_pct,

        -- ── AUM tier bucket ───────────────────────────────────────────────────
        {{ classify_aum_tier('aum_usd') }}                  as aum_tier,

        -- ════════════════════════════════════════════════════════════════════
        -- DATA QUALITY FLAGS  (1 = issue detected, 0 = ok)
        -- ════════════════════════════════════════════════════════════════════

        -- Null checks
        iff(portfolio_id     is null, 1, 0)  as dq_null_portfolio_id,
        iff(client_id        is null, 1, 0)  as dq_null_client_id,
        iff(aum_usd          is null, 1, 0)  as dq_null_aum,
        iff(inception_date   is null, 1, 0)  as dq_null_inception_date,
        iff(last_review_date is null, 1, 0)  as dq_null_review_date,
        iff(status           is null, 1, 0)  as dq_null_status,

        -- Numeric range violations
        iff(aum_usd           <= 0,   1, 0)  as dq_non_positive_aum,
        iff(nav_per_unit      <= 0,   1, 0)  as dq_non_positive_nav,
        iff(management_fee_pct < 0,   1, 0)  as dq_negative_mgmt_fee,
        iff(management_fee_pct > 5.0, 1, 0)  as dq_mgmt_fee_too_high,
        iff(performance_fee_pct > 50, 1, 0)  as dq_perf_fee_too_high,
        iff(ytd_return_pct < -100,    1, 0)  as dq_ytd_below_neg100,

        -- Date logic violations
        iff(last_review_date < inception_date, 1, 0)  as dq_review_before_inception,
        iff(inception_date > current_date(),   1, 0)  as dq_future_inception_date,

        -- Format / pattern violations (Snowflake REGEXP_LIKE)
        iff(not regexp_like(portfolio_id, '^PORT-[0-9]{6}$'), 1, 0)  as dq_bad_portfolio_id_fmt,
        iff(not regexp_like(client_id,    '^CLT-[0-9]{5}$'),  1, 0)  as dq_bad_client_id_fmt,
        iff(length(currency) != 3,                             1, 0)  as dq_bad_currency_len,

        -- Category violations
        iff(status not in ('Active','Closed','Suspended','Under Review'),       1, 0) as dq_invalid_status,
        iff(asset_class not in ('Equities','Fixed Income','Cash & Equivalents',
            'Real Estate','Hedge Funds','Private Equity','Commodities','Crypto'),1, 0) as dq_invalid_asset_class,
        iff(risk_profile not in ('Conservative','Moderate',
            'Aggressive','Ultra-High Risk'),                                     1, 0) as dq_invalid_risk_profile,
        iff(client_tier not in ('Retail HNW','HNWI','UHNWI',
            'Family Office','Institutional'),                                    1, 0) as dq_invalid_client_tier

    from staged

),

scored as (

    select
        *,

        -- Total DQ flag count (0 = perfect row)
        (
            dq_null_portfolio_id + dq_null_client_id + dq_null_aum +
            dq_null_inception_date + dq_null_review_date + dq_null_status +
            dq_non_positive_aum + dq_non_positive_nav + dq_negative_mgmt_fee +
            dq_mgmt_fee_too_high + dq_perf_fee_too_high + dq_ytd_below_neg100 +
            dq_review_before_inception + dq_future_inception_date +
            dq_bad_portfolio_id_fmt + dq_bad_client_id_fmt + dq_bad_currency_len +
            dq_invalid_status + dq_invalid_asset_class +
            dq_invalid_risk_profile + dq_invalid_client_tier
        ) as dq_total_flags,

        -- Human-readable quality label
        case
            when (
                dq_null_portfolio_id + dq_null_client_id + dq_null_aum +
                dq_null_inception_date + dq_null_review_date + dq_null_status +
                dq_non_positive_aum + dq_non_positive_nav + dq_negative_mgmt_fee +
                dq_mgmt_fee_too_high + dq_perf_fee_too_high + dq_ytd_below_neg100 +
                dq_review_before_inception + dq_future_inception_date +
                dq_bad_portfolio_id_fmt + dq_bad_client_id_fmt + dq_bad_currency_len +
                dq_invalid_status + dq_invalid_asset_class +
                dq_invalid_risk_profile + dq_invalid_client_tier
            ) = 0   then 'PASS'
            when (
                dq_null_portfolio_id + dq_null_client_id + dq_null_aum +
                dq_null_inception_date + dq_null_review_date + dq_null_status +
                dq_non_positive_aum + dq_non_positive_nav + dq_negative_mgmt_fee +
                dq_mgmt_fee_too_high + dq_perf_fee_too_high + dq_ytd_below_neg100 +
                dq_review_before_inception + dq_future_inception_date +
                dq_bad_portfolio_id_fmt + dq_bad_client_id_fmt + dq_bad_currency_len +
                dq_invalid_status + dq_invalid_asset_class +
                dq_invalid_risk_profile + dq_invalid_client_tier
            ) <= 2  then 'WARNING'
            else 'FAIL'
        end as dq_quality_label

    from enriched

)

select * from scored
