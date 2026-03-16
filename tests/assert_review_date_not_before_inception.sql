-- tests/assert_review_date_not_before_inception.sql
-- dbt-core 1.11.7
-- Singular test: last_review_date must never be earlier than inception_date.
-- Returns rows = failures. dbt fails the test if any rows are returned.

select
    portfolio_id,
    inception_date,
    last_review_date,
    datediff('day', last_review_date, inception_date) as days_violation
from {{ ref('stg_aum_orders') }}
where
    inception_date   is not null
    and last_review_date is not null
    and last_review_date < inception_date
