-- models/marts/mart_aum_dq_report.sql
-- dbt-core 1.11.7 | dbt-snowflake 1.11.3
--
-- Purpose: Single-row aggregate DQ report with pass/warn/fail counts and rates.

{{
  config(
    materialized = 'table',
    tags         = ['marts', 'aum', 'dq_report']
  )
}}

with enriched as (

    select * from {{ ref('int_aum_orders_enriched') }}

),

agg as (

    select
        count(*)                                                   as total_records,
        sum(iff(dq_quality_label = 'PASS',    1, 0))              as pass_count,
        sum(iff(dq_quality_label = 'WARNING', 1, 0))              as warning_count,
        sum(iff(dq_quality_label = 'FAIL',    1, 0))              as fail_count,

        -- Per-check failure counts
        sum(dq_null_portfolio_id)                                  as cnt_null_portfolio_id,
        sum(dq_null_client_id)                                     as cnt_null_client_id,
        sum(dq_null_aum)                                           as cnt_null_aum,
        sum(dq_null_inception_date)                                as cnt_null_inception_date,
        sum(dq_null_review_date)                                   as cnt_null_review_date,
        sum(dq_null_status)                                        as cnt_null_status,
        sum(dq_non_positive_aum)                                   as cnt_non_positive_aum,
        sum(dq_non_positive_nav)                                   as cnt_non_positive_nav,
        sum(dq_negative_mgmt_fee)                                  as cnt_negative_mgmt_fee,
        sum(dq_mgmt_fee_too_high)                                  as cnt_mgmt_fee_too_high,
        sum(dq_perf_fee_too_high)                                  as cnt_perf_fee_too_high,
        sum(dq_ytd_below_neg100)                                   as cnt_ytd_below_neg100,
        sum(dq_review_before_inception)                            as cnt_review_before_inception,
        sum(dq_future_inception_date)                              as cnt_future_inception_date,
        sum(dq_bad_portfolio_id_fmt)                               as cnt_bad_portfolio_id_fmt,
        sum(dq_bad_client_id_fmt)                                  as cnt_bad_client_id_fmt,
        sum(dq_bad_currency_len)                                   as cnt_bad_currency_len,
        sum(dq_invalid_status)                                     as cnt_invalid_status,
        sum(dq_invalid_asset_class)                                as cnt_invalid_asset_class,
        sum(dq_invalid_risk_profile)                               as cnt_invalid_risk_profile,
        sum(dq_invalid_client_tier)                                as cnt_invalid_client_tier,

        round(avg(dq_total_flags), 4)                              as avg_flags_per_row,
        current_timestamp()                                        as report_run_at

    from enriched

)

select
    *,
    round(pass_count    * 100.0 / nullif(total_records, 0), 2)  as pass_rate_pct,
    round(warning_count * 100.0 / nullif(total_records, 0), 2)  as warning_rate_pct,
    round(fail_count    * 100.0 / nullif(total_records, 0), 2)  as fail_rate_pct
from agg
