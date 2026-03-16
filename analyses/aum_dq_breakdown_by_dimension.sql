-- analyses/aum_dq_breakdown_by_dimension.sql
-- dbt-core 1.11.7
-- Ad-hoc analysis: slice DQ pass rates by asset_class, client_tier,
-- geography, and risk_profile.
-- Compile with: dbt compile --select analyses/aum_dq_breakdown_by_dimension
-- Then run the compiled SQL directly in Snowflake.

with enriched as (

    select * from {{ ref('int_aum_orders_enriched') }}

),

by_asset_class as (
    select
        'asset_class'                                               as dimension,
        asset_class                                                 as dimension_value,
        count(*)                                                    as total_records,
        sum(iff(dq_quality_label = 'PASS',    1, 0))               as pass_count,
        sum(iff(dq_quality_label = 'WARNING', 1, 0))               as warning_count,
        sum(iff(dq_quality_label = 'FAIL',    1, 0))               as fail_count,
        round(avg(dq_total_flags), 3)                              as avg_flags
    from enriched
    group by asset_class
),

by_client_tier as (
    select
        'client_tier'                                               as dimension,
        client_tier                                                 as dimension_value,
        count(*)                                                    as total_records,
        sum(iff(dq_quality_label = 'PASS',    1, 0))               as pass_count,
        sum(iff(dq_quality_label = 'WARNING', 1, 0))               as warning_count,
        sum(iff(dq_quality_label = 'FAIL',    1, 0))               as fail_count,
        round(avg(dq_total_flags), 3)                              as avg_flags
    from enriched
    group by client_tier
),

by_risk_profile as (
    select
        'risk_profile'                                              as dimension,
        risk_profile                                                as dimension_value,
        count(*)                                                    as total_records,
        sum(iff(dq_quality_label = 'PASS',    1, 0))               as pass_count,
        sum(iff(dq_quality_label = 'WARNING', 1, 0))               as warning_count,
        sum(iff(dq_quality_label = 'FAIL',    1, 0))               as fail_count,
        round(avg(dq_total_flags), 3)                              as avg_flags
    from enriched
    group by risk_profile
),

by_geography as (
    select
        'geography'                                                 as dimension,
        geography                                                   as dimension_value,
        count(*)                                                    as total_records,
        sum(iff(dq_quality_label = 'PASS',    1, 0))               as pass_count,
        sum(iff(dq_quality_label = 'WARNING', 1, 0))               as warning_count,
        sum(iff(dq_quality_label = 'FAIL',    1, 0))               as fail_count,
        round(avg(dq_total_flags), 3)                              as avg_flags
    from enriched
    group by geography
),

by_status as (
    select
        'status'                                                    as dimension,
        status                                                      as dimension_value,
        count(*)                                                    as total_records,
        sum(iff(dq_quality_label = 'PASS',    1, 0))               as pass_count,
        sum(iff(dq_quality_label = 'WARNING', 1, 0))               as warning_count,
        sum(iff(dq_quality_label = 'FAIL',    1, 0))               as fail_count,
        round(avg(dq_total_flags), 3)                              as avg_flags
    from enriched
    group by status
),

all_dims as (
    select * from by_asset_class
    union all select * from by_client_tier
    union all select * from by_risk_profile
    union all select * from by_geography
    union all select * from by_status
)

select
    dimension,
    dimension_value,
    total_records,
    pass_count,
    warning_count,
    fail_count,
    avg_flags,
    round(pass_count    * 100.0 / nullif(total_records, 0), 2) as pass_rate_pct,
    round(warning_count * 100.0 / nullif(total_records, 0), 2) as warning_rate_pct,
    round(fail_count    * 100.0 / nullif(total_records, 0), 2) as fail_rate_pct
from all_dims
order by dimension, pass_rate_pct asc
