-- macros/generate_dq_flags.sql
-- dbt-core 1.11.7 | Snowflake dialect
--
-- Reusable macros for generating DQ flag columns and scoring.
-- Call {{ generate_aum_dq_flags() }} inside a SELECT to emit all 21 flag columns.

-- ─────────────────────────────────────────────────────────────────────────────
-- generate_aum_dq_flags
-- Emits 21 DQ flag columns (1 = issue, 0 = ok) for the AUM orders domain.
-- Expects the calling model to already have all staging columns in scope.
-- Usage: SELECT col1, col2, {{ generate_aum_dq_flags() }} FROM staged
-- ─────────────────────────────────────────────────────────────────────────────
{% macro generate_aum_dq_flags() %}

    -- Null flags
    iff(portfolio_id     is null, 1, 0)  as dq_null_portfolio_id,
    iff(client_id        is null, 1, 0)  as dq_null_client_id,
    iff(aum_usd          is null, 1, 0)  as dq_null_aum,
    iff(inception_date   is null, 1, 0)  as dq_null_inception_date,
    iff(last_review_date is null, 1, 0)  as dq_null_review_date,
    iff(status           is null, 1, 0)  as dq_null_status,

    -- Numeric range flags
    iff(aum_usd           <= 0,    1, 0) as dq_non_positive_aum,
    iff(nav_per_unit      <= 0,    1, 0) as dq_non_positive_nav,
    iff(management_fee_pct < 0,    1, 0) as dq_negative_mgmt_fee,
    iff(management_fee_pct > 5.0,  1, 0) as dq_mgmt_fee_too_high,
    iff(performance_fee_pct > 50,  1, 0) as dq_perf_fee_too_high,
    iff(ytd_return_pct < -100,     1, 0) as dq_ytd_below_neg100,

    -- Date logic flags
    iff(last_review_date < inception_date, 1, 0) as dq_review_before_inception,
    iff(inception_date > current_date(),   1, 0) as dq_future_inception_date,

    -- Format flags (Snowflake REGEXP_LIKE)
    iff(not regexp_like(portfolio_id, '^PORT-[0-9]{6}$'), 1, 0) as dq_bad_portfolio_id_fmt,
    iff(not regexp_like(client_id,    '^CLT-[0-9]{5}$'),  1, 0) as dq_bad_client_id_fmt,
    iff(length(currency) != 3,                             1, 0) as dq_bad_currency_len,

    -- Category flags
    iff(status not in (
        'Active', 'Closed', 'Suspended', 'Under Review'
    ), 1, 0) as dq_invalid_status,

    iff(asset_class not in (
        'Equities', 'Fixed Income', 'Cash & Equivalents', 'Real Estate',
        'Hedge Funds', 'Private Equity', 'Commodities', 'Crypto'
    ), 1, 0) as dq_invalid_asset_class,

    iff(risk_profile not in (
        'Conservative', 'Moderate', 'Aggressive', 'Ultra-High Risk'
    ), 1, 0) as dq_invalid_risk_profile,

    iff(client_tier not in (
        'Retail HNW', 'HNWI', 'UHNWI', 'Family Office', 'Institutional'
    ), 1, 0) as dq_invalid_client_tier

{% endmacro %}


-- ─────────────────────────────────────────────────────────────────────────────
-- sum_dq_flags
-- Sums a list of flag column names into a total integer score.
-- Usage: {{ sum_dq_flags(['dq_null_aum', 'dq_non_positive_aum', ...]) }}
-- ─────────────────────────────────────────────────────────────────────────────
{% macro sum_dq_flags(flag_columns) %}
(
    {% for col in flag_columns %}
        {{ col }}{% if not loop.last %} + {% endif %}
    {% endfor %}
)
{% endmacro %}


-- ─────────────────────────────────────────────────────────────────────────────
-- dq_quality_label
-- Returns PASS / WARNING / FAIL from a flag count expression.
-- Usage: {{ dq_quality_label('dq_total_flags') }}
-- ─────────────────────────────────────────────────────────────────────────────
{% macro dq_quality_label(flag_count_expr, warning_threshold=2) %}
    case
        when {{ flag_count_expr }} = 0                      then 'PASS'
        when {{ flag_count_expr }} <= {{ warning_threshold }} then 'WARNING'
        else 'FAIL'
    end
{% endmacro %}


-- ─────────────────────────────────────────────────────────────────────────────
-- all_aum_flag_columns
-- Returns a Jinja list of all 21 DQ flag column names.
-- Useful for passing into sum_dq_flags or building dynamic SQL.
-- Usage: call all_aum_flag_columns() and assign the return value
-- ─────────────────────────────────────────────────────────────────────────────
{% macro all_aum_flag_columns() %}
    {{- return([
        'dq_null_portfolio_id',
        'dq_null_client_id',
        'dq_null_aum',
        'dq_null_inception_date',
        'dq_null_review_date',
        'dq_null_status',
        'dq_non_positive_aum',
        'dq_non_positive_nav',
        'dq_negative_mgmt_fee',
        'dq_mgmt_fee_too_high',
        'dq_perf_fee_too_high',
        'dq_ytd_below_neg100',
        'dq_review_before_inception',
        'dq_future_inception_date',
        'dq_bad_portfolio_id_fmt',
        'dq_bad_client_id_fmt',
        'dq_bad_currency_len',
        'dq_invalid_status',
        'dq_invalid_asset_class',
        'dq_invalid_risk_profile',
        'dq_invalid_client_tier'
    ]) -}}
{% endmacro %}
