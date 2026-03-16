{% macro test_assert_column_values_in_set(model, column_name, allowed_values, quote_values=true) %}

{% set formatted = [] %}
{% for v in allowed_values %}
    {% if quote_values %}
        {% do formatted.append("'" ~ v ~ "'") %}
    {% else %}
        {% do formatted.append(v | string) %}
    {% endif %}
{% endfor %}

select
    {{ column_name }}           as failing_value,
    count(*)                    as row_count
from {{ model }}
where
    {{ column_name }} is not null
    and {{ column_name }} not in ({{ formatted | join(', ') }})
group by 1

{% endmacro %}


-- ─────────────────────────────────────────────────────────────────────────────
-- test_assert_column_values_between
-- Fails if any non-null value falls outside [min_val, max_val] (inclusive).
-- YAML usage:
--   data_tests:
--     - assert_column_values_between:
--         arguments:
--           min_val: 0
--           max_val: 5.0
-- ─────────────────────────────────────────────────────────────────────────────
{% macro test_assert_column_values_between(model, column_name, min_val, max_val) %}

select
    {{ column_name }}           as failing_value,
    count(*)                    as row_count
from {{ model }}
where
    {{ column_name }} is not null
    and (
        {{ column_name }} < {{ min_val }}
        or {{ column_name }} > {{ max_val }}
    )
group by 1

{% endmacro %}


-- ─────────────────────────────────────────────────────────────────────────────
-- test_assert_no_duplicate_combinations
-- Fails if any combination of the given columns appears more than once.
-- Model-level test.
-- YAML usage (under model data_tests, not column):
--   data_tests:
--     - assert_no_duplicate_combinations:
--         arguments:
--           combination_of_columns:
--             - portfolio_id
--             - client_id
-- ─────────────────────────────────────────────────────────────────────────────
{% macro test_assert_no_duplicate_combinations(model, combination_of_columns) %}

with grouped as (

    select
        {{ combination_of_columns | join(', ') }},
        count(*) as row_count
    from {{ model }}
    group by {{ combination_of_columns | join(', ') }}

)

select *
from grouped
where row_count > 1

{% endmacro %}


-- ─────────────────────────────────────────────────────────────────────────────
-- test_assert_date_column_not_in_future
-- Fails if any non-null date value is after today.
-- YAML usage:
--   data_tests:
--     - assert_date_column_not_in_future
-- ─────────────────────────────────────────────────────────────────────────────
{% macro test_assert_date_column_not_in_future(model, column_name) %}

select
    {{ column_name }}           as failing_date,
    count(*)                    as row_count
from {{ model }}
where
    {{ column_name }} is not null
    and cast({{ column_name }} as date) > current_date()
group by 1

{% endmacro %}


-- ─────────────────────────────────────────────────────────────────────────────
-- test_assert_date_a_before_date_b
-- Fails if date_column_b < date_column_a for any row.
-- Model-level test — pass both column names.
-- YAML usage (under model data_tests):
--   data_tests:
--     - assert_date_a_before_date_b:
--         arguments:
--           date_column_a: inception_date
--           date_column_b: last_review_date
-- ─────────────────────────────────────────────────────────────────────────────
{% macro test_assert_date_a_before_date_b(model, date_column_a, date_column_b) %}

select
    {{ date_column_a }}         as start_date,
    {{ date_column_b }}         as end_date,
    count(*)                    as row_count
from {{ model }}
where
    {{ date_column_a }} is not null
    and {{ date_column_b }} is not null
    and cast({{ date_column_b }} as date) < cast({{ date_column_a }} as date)
group by 1, 2

{% endmacro %}


-- ─────────────────────────────────────────────────────────────────────────────
-- test_assert_regex_match
-- Fails if any non-null value does NOT match the given Snowflake regex pattern.
-- YAML usage:
--   data_tests:
--     - assert_regex_match:
--         arguments:
--           regex_pattern: "^PORT-[0-9]{6}$"
-- ─────────────────────────────────────────────────────────────────────────────
{% macro test_assert_regex_match(model, column_name, regex_pattern) %}

select
    {{ column_name }}           as failing_value,
    count(*)                    as row_count
from {{ model }}
where
    {{ column_name }} is not null
    and not regexp_like({{ column_name }}, '{{ regex_pattern }}')
group by 1

{% endmacro %}


-- ─────────────────────────────────────────────────────────────────────────────
-- test_assert_column_not_empty_string
-- Fails if any value is an empty string or whitespace-only.
-- YAML usage:
--   data_tests:
--     - assert_column_not_empty_string
-- ─────────────────────────────────────────────────────────────────────────────
{% macro test_assert_column_not_empty_string(model, column_name) %}

select
    {{ column_name }}           as failing_value,
    count(*)                    as row_count
from {{ model }}
where
    {{ column_name }} is not null
    and trim({{ column_name }}) = ''
group by 1

{% endmacro %}


-- ─────────────────────────────────────────────────────────────────────────────
-- test_assert_sum_equals_total
-- Fails if the column sum deviates from expected_total beyond tolerance.
-- Model-level test.
-- YAML usage:
--   data_tests:
--     - assert_sum_equals_total:
--         arguments:
--           column_name: aum_usd
--           expected_total: 1000000000
--           tolerance: 0.01          # 1% tolerance
-- ─────────────────────────────────────────────────────────────────────────────
{% macro test_assert_sum_equals_total(model, column_name, expected_total, tolerance=0.0) %}

with computed as (

    select sum({{ column_name }}) as actual_total
    from {{ model }}

)

select
    {{ expected_total }}        as expected_total,
    actual_total,
    abs(actual_total - {{ expected_total }}) as absolute_diff
from computed
where abs(actual_total - {{ expected_total }}) > ({{ expected_total }} * {{ tolerance }})

{% endmacro %}

{% macro test_assert_column_length_equals(model, column_name, expected_length) %}

select
    {{ column_name }}           as failing_value,
    length({{ column_name }})   as actual_length,
    count(*)                    as row_count
from {{ model }}
where
    {{ column_name }} is not null
    and length({{ column_name }}) != {{ expected_length }}
group by 1, 2

{% endmacro %}
