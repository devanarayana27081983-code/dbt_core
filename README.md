# dbt AUM Orders — Data Quality Project

## Versions

| Component        | Version  |
|------------------|----------|
| dbt-core         | 1.11.7   |
| dbt-snowflake    | 1.11.3   |
| dbt_utils        | 1.3.0    |
| dbt_expectations | 0.10.4   |
| audit_helper     | 0.12.0   |

Python: 3.9+ recommended.

---

## Installation

```bash
# 1. Install adapter
pip install dbt-snowflake==1.11.3

# 2. Verify
dbt --version
# Core: 1.11.7   Plugins: snowflake: 1.11.3

# 3. Copy profiles to dbt home
cp profiles.yml ~/.dbt/profiles.yml

# 4. Set environment variables (or fill in profiles.yml directly for local dev)
export SNOWFLAKE_ACCOUNT="ab12345.us-east-1"
export SNOWFLAKE_USER="your_user"
export SNOWFLAKE_PASSWORD="your_password"
export SNOWFLAKE_ROLE="TRANSFORMER"
export SNOWFLAKE_DATABASE="AUM_DB"
export SNOWFLAKE_WAREHOUSE="COMPUTE_WH"

# 5. Install dbt packages
dbt deps

# 6. Verify connection
dbt debug
```

---

## Snowflake Prerequisites

Run in Snowflake before first `dbt run`:

```sql
-- Create raw schema
CREATE DATABASE IF NOT EXISTS AUM_DB;
CREATE SCHEMA  IF NOT EXISTS AUM_DB.RAW;

-- Create staging schemas (dbt will create these automatically, but you can pre-create)
CREATE SCHEMA IF NOT EXISTS AUM_DB.DBT_DEV_STAGING;
CREATE SCHEMA IF NOT EXISTS AUM_DB.DBT_DEV_MARTS;

-- Grant permissions to your dbt role
GRANT USAGE  ON DATABASE AUM_DB TO ROLE TRANSFORMER;
GRANT USAGE  ON ALL SCHEMAS IN DATABASE AUM_DB TO ROLE TRANSFORMER;
GRANT SELECT ON ALL TABLES   IN SCHEMA AUM_DB.RAW TO ROLE TRANSFORMER;
GRANT CREATE TABLE ON SCHEMA AUM_DB.DBT_DEV_STAGING TO ROLE TRANSFORMER;
GRANT CREATE TABLE ON SCHEMA AUM_DB.DBT_DEV_MARTS   TO ROLE TRANSFORMER;

-- Load your file (CSV example — adjust for Parquet/Avro/ORC/JSON as needed)
COPY INTO AUM_DB.RAW.AUM_ORDERS
FROM @your_internal_stage/aum_orders.csv
FILE_FORMAT = (
    TYPE                          = 'CSV'
    FIELD_OPTIONALLY_ENCLOSED_BY  = '"'
    SKIP_HEADER                   = 1
    NULL_IF                       = ('NULL', 'null', '')
    EMPTY_FIELD_AS_NULL           = TRUE
)
ON_ERROR = 'CONTINUE';
```

---

## Running the Project

```bash
# Run ALL models (staging → intermediate → marts)
dbt run

# Run by layer
dbt run --select staging
dbt run --select intermediate
dbt run --select marts

# Run a single model
dbt run --select stg_aum_orders
dbt run --select mart_aum_orders_clean

# Run ALL tests
dbt test

# Run tests for a specific model
dbt test --select stg_aum_orders
dbt test --select mart_aum_orders_clean

# Run only singular tests
dbt test --select test_type:singular

# Run only schema (generic) tests
dbt test --select test_type:generic

# Run source freshness check
dbt source freshness

# Compile analysis SQL (then run the compiled output in Snowflake)
dbt compile --select analyses/aum_dq_breakdown_by_dimension

# Override variables at runtime
dbt run --vars '{"max_management_fee": 3.0, "source_schema": "STAGING"}'

# Generate and serve documentation
dbt docs generate
dbt docs serve
```

---

## Project Structure

```
dbt_aum_project_v2/
│
├── dbt_project.yml                            # Project config, vars, materializations
├── packages.yml                               # Pinned package versions
├── profiles.yml                               # Snowflake connection (→ ~/.dbt/)
├── README.md
│
├── models/
│   ├── staging/
│   │   ├── sources.yml                        # Source definition + source-level tests
│   │   ├── stg_aum_orders.sql                 # VIEW: trim, cast, normalise raw data
│   │   └── stg_aum_orders.yml                 # Column + model-level tests (data_tests:)
│   │
│   ├── intermediate/
│   │   └── int_aum_orders_enriched.sql        # EPHEMERAL: 21 DQ flags + quality label
│   │
│   └── marts/
│       ├── mart_aum_orders_clean.sql          # TABLE: PASS records only
│       ├── mart_aum_dq_report.sql             # TABLE: 1-row aggregate DQ scorecard
│       ├── mart_aum_dq_failures.sql           # TABLE: WARNING + FAIL rows for triage
│       └── schema.yml                         # Mart model tests (data_tests:)
│
├── macros/
│   ├── generic_tests.sql                      # 7 custom generic tests
│   ├── generate_dq_flags.sql                  # generate_aum_dq_flags(), sum_dq_flags(), dq_quality_label()
│   └── utils.sql                              # safe_divide, classify_aum_tier, generate_schema_name, etc.
│
├── tests/
│   ├── assert_review_date_not_before_inception.sql
│   ├── assert_active_portfolios_have_positive_aum.sql
│   ├── assert_total_fee_not_unreasonable.sql
│   └── assert_clean_mart_equals_pass_count.sql
│
└── analyses/
    └── aum_dq_breakdown_by_dimension.sql      # DQ pass rate sliced by 5 dimensions
```

---

## Data Quality Checks (21 flags)

| # | Flag Column               | Category      | Rule                                         |
|---|---------------------------|---------------|----------------------------------------------|
| 1 | dq_null_portfolio_id      | Null          | portfolio_id IS NOT NULL                     |
| 2 | dq_null_client_id         | Null          | client_id IS NOT NULL                        |
| 3 | dq_null_aum               | Null          | aum_usd IS NOT NULL                          |
| 4 | dq_null_inception_date    | Null          | inception_date IS NOT NULL                   |
| 5 | dq_null_review_date       | Null          | last_review_date IS NOT NULL                 |
| 6 | dq_null_status            | Null          | status IS NOT NULL                           |
| 7 | dq_non_positive_aum       | Range         | aum_usd > 0                                  |
| 8 | dq_non_positive_nav       | Range         | nav_per_unit > 0                             |
| 9 | dq_negative_mgmt_fee      | Range         | management_fee_pct >= 0                      |
|10 | dq_mgmt_fee_too_high      | Range         | management_fee_pct <= 5.0                    |
|11 | dq_perf_fee_too_high      | Range         | performance_fee_pct <= 50                    |
|12 | dq_ytd_below_neg100       | Range         | ytd_return_pct >= -100                       |
|13 | dq_review_before_inception| Date Logic    | last_review_date >= inception_date           |
|14 | dq_future_inception_date  | Date Logic    | inception_date <= current_date()             |
|15 | dq_bad_portfolio_id_fmt   | Format        | Matches ^PORT-[0-9]{6}$                      |
|16 | dq_bad_client_id_fmt      | Format        | Matches ^CLT-[0-9]{5}$                       |
|17 | dq_bad_currency_len       | Format        | len(currency) = 3                            |
|18 | dq_invalid_status         | Category      | status IN ('Active','Closed',...)            |
|19 | dq_invalid_asset_class    | Category      | asset_class IN ('Equities',...)              |
|20 | dq_invalid_risk_profile   | Category      | risk_profile IN ('Conservative',...)         |
|21 | dq_invalid_client_tier    | Category      | client_tier IN ('Retail HNW',...)            |

**Quality Labels:**
- `PASS` — 0 flags
- `WARNING` — 1–2 flags
- `FAIL` — 3+ flags

---

## dbt 1.8+ Syntax Notes

This project uses the **`data_tests:`** key (introduced in dbt 1.8, replaces the deprecated `tests:` key).
If you downgrade to dbt < 1.8, rename all `data_tests:` → `tests:` in `.yml` files.

```yaml
# dbt >= 1.8  (this project)
columns:
  - name: portfolio_id
    data_tests:
      - not_null
      - unique

# dbt < 1.8  (legacy syntax)
columns:
  - name: portfolio_id
    tests:
      - not_null
      - unique
```
