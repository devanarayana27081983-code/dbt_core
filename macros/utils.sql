-- macros/utils.sql
-- dbt-core 1.11.7 | Snowflake dialect
-- General-purpose utility macros used across the AUM dbt project.

-- ─────────────────────────────────────────────────────────────────────────────
-- classify_aum_tier
-- Bucket AUM USD value into labelled tiers.
-- Usage: {{ classify_aum_tier('aum_usd') }}
-- ─────────────────────────────────────────────────────────────────────────────
{% macro classify_aum_tier(aum_column) %}
    case
        when {{ aum_column }} >= 100000000  then 'Mega (100M+)'
        when {{ aum_column }} >= 10000000   then 'Large (10M-100M)'
        when {{ aum_column }} >= 1000000    then 'Mid (1M-10M)'
        when {{ aum_column }} is not null   then 'Small (<1M)'
        else null
    end
{% endmacro %}


-- ─────────────────────────────────────────────────────────────────────────────
-- safe_divide
-- Returns NULL instead of a divide-by-zero error.
-- Usage: {{ safe_divide('aum_usd', 'nav_per_unit') }}
-- ─────────────────────────────────────────────────────────────────────────────
{% macro safe_divide(numerator, denominator) %}
    iff(
        {{ denominator }} = 0 or {{ denominator }} is null,
        null,
        {{ numerator }} / {{ denominator }}
    )
{% endmacro %}


-- ─────────────────────────────────────────────────────────────────────────────
-- nullif_empty
-- Treats empty/whitespace strings as NULL.
-- Usage: {{ nullif_empty('client_name') }}
-- ─────────────────────────────────────────────────────────────────────────────
{% macro nullif_empty(column_name) %}
    nullif(trim({{ column_name }}), '')
{% endmacro %}


-- ─────────────────────────────────────────────────────────────────────────────
-- coalesce_zero
-- Replaces NULL numeric with 0.
-- Usage: {{ coalesce_zero('performance_fee_pct') }}
-- ─────────────────────────────────────────────────────────────────────────────
{% macro coalesce_zero(column_name) %}
    coalesce({{ column_name }}, 0)
{% endmacro %}


-- ─────────────────────────────────────────────────────────────────────────────
-- date_diff_days
-- Days between two date columns, returns NULL if either is NULL.
-- Usage: {{ date_diff_days('inception_date', 'last_review_date') }}
-- ─────────────────────────────────────────────────────────────────────────────
{% macro date_diff_days(start_col, end_col) %}
    iff(
        {{ start_col }} is null or {{ end_col }} is null,
        null,
        datediff('day', cast({{ start_col }} as date), cast({{ end_col }} as date))
    )
{% endmacro %}


-- ─────────────────────────────────────────────────────────────────────────────
-- current_timestamp_utc
-- Consistent UTC timestamp for audit columns (Snowflake syntax).
-- Usage: {{ current_timestamp_utc() }}
-- ─────────────────────────────────────────────────────────────────────────────
{% macro current_timestamp_utc() %}
    convert_timezone('UTC', current_timestamp())
{% endmacro %}


-- ─────────────────────────────────────────────────────────────────────────────
-- generate_schema_name  (dbt built-in override)
-- Appends the custom schema to the target schema prefix:
--   dev + staging  →  dbt_dev_staging
--   prod + marts   →  dbt_prod_marts
-- ─────────────────────────────────────────────────────────────────────────────
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- set default_schema = target.schema -%}
    {%- if custom_schema_name is none -%}
        {{ default_schema }}
    {%- else -%}
        {{ default_schema }}_{{ custom_schema_name | trim }}
    {%- endif -%}
{%- endmacro %}
