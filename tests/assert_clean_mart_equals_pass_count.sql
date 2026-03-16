-- tests/assert_clean_mart_equals_pass_count.sql
-- dbt-core 1.11.7
-- Singular test: mart_aum_orders_clean row count must exactly equal
-- the number of PASS records in int_aum_orders_enriched.
-- Any divergence indicates a filter logic bug between the two models.

with pass_records as (
    select count(*) as expected
    from {{ ref('int_aum_orders_enriched') }}
    where dq_quality_label = 'PASS'
),

clean_mart as (
    select count(*) as actual
    from {{ ref('mart_aum_orders_clean') }}
)

-- Return a row only if counts diverge — dbt treats any returned row as failure
select
    p.expected,
    c.actual,
    p.expected - c.actual as discrepancy
from pass_records p
cross join clean_mart c
where p.expected != c.actual
