-- models/staging/stg_aum_orders.sql
-- dbt-core 1.11.7 | dbt-snowflake 1.11.3
--
-- Purpose: Cast, trim, and lightly clean raw source data.
--          No business logic — transformations only.
--
-- Cast strategy (Snowflake):
--   Numeric already NUMBER(x,y)  -> ::float / ::integer  (direct cast, no TRY needed)
--   Numeric stored as VARCHAR    -> TRY_TO_DOUBLE() / TRY_TO_NUMBER()
--   Dates stored as VARCHAR      -> TRY_TO_DATE()
--   Dates already DATE type      -> ::date
--   Current file uses ::float for numeric and TRY_TO_DATE for dates,
--   which safely handles both VARCHAR and native DATE source types.

{{
  config(
    materialized = 'view',
    tags         = ['staging', 'aum']
  )
}}

with source as (

    select * from {{ source('aum_raw', 'aum_orders') }}

),

cleaned as (

    select
        -- Identifiers
        trim(portfolio_id)                              as portfolio_id,
        trim(client_id)                                 as client_id,

        -- Client attributes
        trim(client_name)                               as client_name,
        trim(client_tier)                               as client_tier,
        trim(relationship_manager)                      as relationship_manager,

        -- Portfolio metadata
        trim(custodian)                                 as custodian,
        trim(geography)                                 as geography,
        upper(trim(currency))                           as currency,
        trim(asset_class)                               as asset_class,
        trim(risk_profile)                              as risk_profile,
        trim(benchmark)                                 as benchmark,
        trim(status)                                    as status,

        -- Financial columns
        -- ::float works when source is NUMBER(x,y); use TRY_TO_DOUBLE() if VARCHAR
        aum_usd::float                                  as aum_usd,
        nav_per_unit::float                             as nav_per_unit,
        ytd_return_pct::float                           as ytd_return_pct,
        inception_return_pct::float                     as inception_return_pct,
        management_fee_pct::float                       as management_fee_pct,
        performance_fee_pct::integer                    as performance_fee_pct,

        -- Date columns
        -- TRY_TO_DATE handles both VARCHAR ('2024-01-15') and native DATE types
        try_to_date(inception_date::varchar)            as inception_date,
        try_to_date(last_review_date::varchar)          as last_review_date,

        -- Audit metadata
        convert_timezone('UTC', current_timestamp())    as _loaded_at

    from source

)

select * from cleaned
