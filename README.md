## Setup

1. Download Docker Desktop (if you don’t have installed) using the official website, install and launch.
2. Fork this Github project to you Github account. Clone the forked repo to your device.
3. Open your Command Prompt or Terminal, navigate to that folder, and run the command `docker compose up`.
4. Now you have launched a local Postgres database with the following credentials:
 ```
    Host: localhost
    User: admin
    Password: admin
    Port: 5432 
```
5. Connect to the db via a preferred tool (e.g. DataGrip, Dbeaver etc)
6. Install dbt-core and dbt-postgres using pip (if you don’t have) on your preferred environment.
7. Now you can run `dbt run` with the test model and check public_pipedrive_analytics schema to see the dbt result (with one test model)

## Project
1. Remove the test model once you make sure it works
2. Dive deep into the Pipedrive CRM source data to gain a thorough understanding of all its details. (You may also research the Pipedrive CRM tool terms).
3. Define DBT sources and build the necessary layers organizing the data flow for optimal relevance and maintainability.
4. Build a reporting model (rep_sales_funnel_monthly) with monthly intervals, incorporating the following funnel steps (KPIs):  
  &nbsp;&nbsp;&nbsp;Step 1: Lead Generation  
  &nbsp;&nbsp;&nbsp;Step 2: Qualified Lead  
  &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;Step 2.1: Sales Call 1  
  &nbsp;&nbsp;&nbsp;Step 3: Needs Assessment  
  &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;Step 3.1: Sales Call 2  
  &nbsp;&nbsp;&nbsp;Step 4: Proposal/Quote Preparation  
  &nbsp;&nbsp;&nbsp;Step 5: Negotiation  
  &nbsp;&nbsp;&nbsp;Step 6: Closing  
  &nbsp;&nbsp;&nbsp;Step 7: Implementation/Onboarding  
  &nbsp;&nbsp;&nbsp;Step 8: Follow-up/Customer Success  
  &nbsp;&nbsp;&nbsp;Step 9: Renewal/Expansion
5. Column names of the reporting model: `month`, `kpi_name`, `funnel_step`, `deals_count`
6. “Git commit” all the changes and create a PR to your forked repo (not the original one). Send your repo link to us.

## Solution

## Table of Contents
 
1. [Project Context](#1-project-context)
2. [Assumptions & Decisions](#2-assumptions--decisions)
3. [Project Definition](#3-project-definition)
4. [Source Data Understanding](#4-source-data-understanding)
5. [ERD — Staging Layer](#5-erd--staging-layer)
6. [Data Quality & Testing Strategy](#6-data-quality--testing-strategy)
7. [Improvements & Future Work](#7-improvements--future-work)
 
---
 
## 1. Project Context
 
### What is Pipedrive?
 
Pipedrive is a web-based CRM (Customer Relationship Management) platform designed to help sales teams manage deals, contacts, and activities throughout the sales process. Its core data model revolves around **deals** — ongoing conversations with prospects that move through a series of **pipeline stages** until they are either won or lost.
 
Key Pipedrive entities relevant to this project:
 
| Entity | Description |
|---|---|
| **Leads** | Unqualified prospects held in the Leads Inbox before they are converted into deals. |
| **Deals** | The central transactional object — an active sales opportunity progressing through pipeline stages. |
| **Stages** | Discrete steps in a pipeline that a deal moves through (e.g. Qualified Lead, Negotiation). |
| **Activities** | Actions taken to advance a deal — calls, meetings, follow-ups. Linked to deals and contacts. |
| **Users** | Sales representatives and managers who own and manage deals and activities. |

### Purpose of This Pipeline
 
This pipeline transforms raw Pipedrive CRM data loaded into PostgreSQL into a clean, tested, and documented analytics model. The primary deliverable is a **monthly sales funnel reporting model** that tracks how many deals entered each stage of the sales process in each calendar month.
 
**North star output — `rep_sales_funnel_monthly`:**
 
| Column | Description |
|---|---|
| `month` | First day of the reporting month (YYYY-MM-01) |
| `kpi_name` | Human-readable funnel step label |
| `funnel_step` | Numeric funnel step identifier (1, 2, 2.1, 3, 3.1, 4–9) |
| `deals_count` | Count of distinct deals that entered this funnel step in the month |

---
 
## 2. Assumptions & Decisions
 
### KPI Definitions — Sales Funnel Steps
 
The pipeline tracks 11 funnel steps across 9 business stages. Steps 2.1 and 3.1 are activity-driven; all others are stage-driven.
 
| Step | KPI Name | Type | Definition |
|---|---|---|---|
| 1 | Lead Generation | Stage | Deal creation — the `add_time` record in `deal_changes`. Represents the moment a lead was converted to a deal in Pipedrive's Leads Inbox. |
| 2 | Qualified Lead | Stage | Deal moved to the Qualified Lead pipeline stage. |
| 2.1 | Sales Call 1 | Activity | First `meeting` activity logged on a deal, within the Qualified Lead stage window (after Stage 2, before Stage 3). |
| 3 | Needs Assessment | Stage | Deal moved to the Needs Assessment pipeline stage. |
| 3.1 | Sales Call 2 | Activity | First `sc_2` activity logged on a deal, within the Needs Assessment stage window (after Stage 3, before Stage 4). |
| 4 | Proposal/Quote Preparation | Stage | Deal moved to the Proposal/Quote Preparation stage. |
| 5 | Negotiation | Stage | Deal moved to the Negotiation stage. |
| 6 | Closing | Stage | Deal moved to the Closing stage. |
| 7 | Implementation/Onboarding | Stage | Deal moved to the Implementation/Onboarding stage. |
| 8 | Follow-up/Customer Success | Stage | Deal moved to the Follow-up/Customer Success stage. |
| 9 | Renewal/Expansion | Stage | Deal moved to the Renewal/Expansion stage. |
 
### Key Decisions & Rationale
 
The following decisions were made during the design and build process. Each is recorded in full in `DECISION_LOG.md`.
 
- **`add_time` is the canonical Step 1 (Lead Generation) event.** Per Pipedrive's data model, a deal originates in the Leads Inbox before being explicitly assigned to Stage 1 in the pipeline. The `add_time` record represents the true, earliest entry into the funnel and consistently precedes the `stage_id = 1` change event — sometimes by days or weeks. As a result, `stage_id = 1` is excluded from stage transitions entirely to avoid double-counting.
 
- **When multiple `add_time` records exist for a deal, only the first is used.** Source data revealed 5 deals with more than one `add_time` record, caused by deal re-entry or re-creation in Pipedrive. Taking the earliest record ensures each deal is counted only once at Step 1 and prevents inflating `deals_count`.
 
- **btree indexes are applied on all table materializations.** PostgreSQL does not auto-index join or filter columns. Indexes are explicitly added on surrogate PKs, `deal_id`, `entry_month`, and `funnel_step_number` to support efficient joins and aggregations. Sort keys are not applicable — they are a Redshift/BigQuery concept with no equivalent in PostgreSQL.
 
- **All activities are counted regardless of completion status.** The reporting goal is to understand how far deals progressed through the funnel. A Sales Call that was scheduled but not yet completed still signals that a deal reached that stage. The `is_done` flag is preserved in the model output for any future downstream filtering.
 
- **Sales Call validity is constrained to stage windows.** A Sales Call 1 (`meeting` activity) is only valid if it occurred after the deal entered Stage 2 (Qualified Lead) and before it entered Stage 3 (Needs Assessment). Sales Call 2 (`sc_2` activity) is only valid between Stage 3 and Stage 4. This ensures that activities logged outside the correct stage context are not counted as funnel progression events. If the upper stage boundary was never reached, any activity after the lower boundary is considered valid.
 
---

## 3. Project Definition
  ### Naming Conventions
 
| Pattern | Example | Rule |
|---|---|---|
| `stg_<source>` | `stg_deal_changes` | Staging — 1:1 with source table, light cleaning only |
| `int_<source>_<subject>` | `int_deal_changes_stages` | Intermediate — business logic and joins |
| `fct_<subject>` | `fct_pipedrive_funnelsteps` | Mart fact — unified event stream |
| `rep_<subject>_<grain>` | `rep_sales_funnel_monthly` | Report — final aggregation, consumer-facing |
 
### Project Structure
 
```
models/
├── staging/                          # 1:1 with source — type casting, renaming, dedup
│   ├── schema/                       # sources.yml + schema.yml
│   ├── stg_activities.sql
│   ├── stg_activity_types.sql
│   ├── stg_deal_changes.sql
│   ├── stg_fields.sql
│   ├── stg_stages.sql
│   └── stg_users.sql
│
├── intermediate/                     # Business logic, joins, event extraction
│   ├── schema/
│   ├── int_deal_changes_stages.sql   # Stage transition events + Lead Generation
│   └── int_activity_meeting_calls.sql # Sales Call 1 & 2 within stage windows
│
├── mart/                             # Unified event stream — stable consumer contract
│   ├── schema/
│   └── fct_pipedrive_funnelsteps.sql # UNION ALL of int layer
│
├── reports/                          # Final aggregation view
│   ├── schema/
│   └── rep_sales_funnel_monthly.sql
│
├── monitoring/                       # Auto-populated by dbt store_failures
│                                     # No custom models — failure tables written
│                                     # here automatically on dbt test runs
│
└── sources/
    └── sources.yml
```
 
### Layer Responsibilities
 
| Layer | Schema | Materialization | Responsibility |
|---|---|---|---|
| **Staging** | `staging` | `view` | Rename columns, cast types, deduplicate. No joins, no business logic. |
| **Intermediate** | `intermediate` | `table` | Extract events, apply business rules, join lookups. The snowflake-style normalization happens here. |
| **Mart** | `marts` | `table` | UNION ALL of int event streams. Stable, indexed, tested consumer contract. |
| **Reports** | `reports` | `view` | Simple aggregation on top of mart. Always fresh. |
| **Monitoring** | `monitoring` | `table` (auto) | dbt test failure rows persisted automatically via `store_failures: true`. |

### Data Load Considerations
 
| Dimension | Assessment |
|---|---|
| **Frequency** | Daily full snapshot per table |
| **Volume** | Low-to-medium CRM scale. `deal_changes` is the largest table (one row per field change per deal). |
| **Veracity** | User-entered data — `new_value` in `deal_changes` is mixed-type and requires careful casting per `changed_field_key`. |
| **Timezone** | `change_time` (deal_changes) and `modified` (users) are timezone-naive. Standardised to assumed UTC throughout. |
| **Historicity** | Full history is native — `deal_changes` is the audit log. No SCD2 required. |
 
---
## 5. ERD — Staging Layer
 
The staging layer is a clean 1:1 representation of the source schema. Relationships shown reflect join keys used in the intermediate layer.
 
```
┌─────────────────────────────────┐
│        stg_deal_changes         │
│─────────────────────────────────│
│ pk_deal_change   varchar  (PK)  │
│ deal_id          integer        │──────────────────────────────────────┐
│ change_time      timestamp      │                                      │
│ changed_field_key varchar       │                                      │
│ new_value        varchar        │                                      │
│  └─ when 'stage_id' ───────────────────────────────┐                  │
│  └─ when 'add_time' → Step 1                        │                  │
└─────────────────────────────────┘                   │                  │
                                                       │                  │
┌─────────────────────────────────┐                   │                  │
│          stg_stages             │                   │                  │
│─────────────────────────────────│                   │                  │
│ stage_id     integer  (PK) ◄────────────────────────┘                  │
│ stage_name   varchar            │                                      │
│ loaded_at    timestamp          │                                      │
└─────────────────────────────────┘                                      │
                                                                         │
┌─────────────────────────────────┐                                      │
│         stg_activities          │                                      │
│─────────────────────────────────│                                      │
│ pk_activity_deal  varchar (PK)  │                                      │
│ activity_id       integer       │                                      │
│ activity_type     varchar ──────────────────┐                          │
│ assigned_user     integer ──────────────┐   │                          │
│ deal_id           integer ◄─────────────────────────────────────────── ┘
│ done              boolean      │        │   │
│ due_to            timestamp    │        │   │
└─────────────────────────────────┘        │   │
                                           │   │
┌─────────────────────────────────┐        │   │
│       stg_activity_types        │        │   │
│─────────────────────────────────│        │   │
│ activity_type_id  integer (PK)  │        │   │
│ activity_type_name varchar      │        │   │
│ active            boolean       │        │   │
│ type              varchar  ◄────────────────-┘
└─────────────────────────────────┘        │
                                           │
┌─────────────────────────────────┐        │
│           stg_users             │        │
│─────────────────────────────────│        │
│ user_id      integer  (PK) ◄────────────-┘
│ user_name    varchar            │
│ user_email   varchar            │
│ user_modified timestamp         │
└─────────────────────────────────┘
 
┌─────────────────────────────────┐
│          stg_fields             │
│─────────────────────────────────│
│ pk_field_value  varchar  (PK)   │
│ field_id        integer         │
│ field_key       varchar         │  ← decodes deal_changes.changed_field_key
│ name            varchar         │
│ field_value_id  varchar         │  ← decodes deal_changes.new_value for dropdowns
│ field_value_label varchar       │
└─────────────────────────────────┘
```
 
---
 
## 6. Data Quality & Testing Strategy
 
### Test Coverage by Layer
 
| Layer | Test Types Applied |
|---|---|
| **Staging** | `not_null`, `unique` on PKs, `accepted_values` on type columns, `relationships` for FK integrity |
| **Intermediate** | `not_null`, `unique` on surrogate PKs, `accepted_values` on funnel step numbers, cross-layer row count checks |
| **Mart** | `not_null`, `unique` on `pk_funnel_event`, `accepted_values` on all categorical columns, `dbt_expectations` range checks |
| **Reports** | `not_null` on all 4 output columns, `accepted_values` on `funnel_step` and `kpi_name`, `dbt_expectations.expect_column_values_to_be_between` on `deals_count` |
 
### dbt Native Tests
 
| Test | Applied To | Purpose |
|---|---|---|
| `not_null` | All PKs, `deal_id`, `entered_at`, `entry_month`, `month` | Ensures no missing values on critical fields |
| `unique` | All surrogate PKs | Ensures grain integrity across all models |
| `accepted_values` | `funnel_step_number`, `event_type`, `event_source`, `kpi_name` | Guards against unexpected values entering the funnel |

### dbt-expectations Tests
 
| Test | Applied To | Purpose |
|---|---|---|
| `expect_column_values_to_be_between` | `deals_count` in `rep_sales_funnel_monthly` | Ensures `deals_count >= 1` for any row that exists |
| `expect_table_row_count_to_be_between` | `fct_pipedrive_funnelsteps` | Guards against empty model runs |
 
### Monitoring Schema
 
All test failures are automatically persisted as queryable tables in the `monitoring` schema via `dbt_project.yml`:
 
```yaml
tests:
  +store_failures: true
  +schema: monitoring
```
 
Failure table naming pattern: `<test_name>_<model_name>_<column_name>`
 
The `monitoring` schema is fully queryable for operational visibility — no custom monitoring models required.
 
### Contract Enforcement
 
dbt column contracts are enforced on all mart and report models:
 
```yaml
config:
  contract:
    enforced: true
```
 
This ensures column names and data types are validated at model run time, preventing silent schema drift.
 
---
 
## 7. Improvements & Future Work
 
### Incrementality
 
Currently all models are built as full refreshes on each `dbt run`. At CRM data volumes this is acceptable, but as `deal_changes` grows the intermediate and mart layers should be converted to incremental models.
 
```sql
-- Example incremental pattern for int_deal_changes_stages
{{ config(materialized='incremental', unique_key='pk_stage_event') }}
 
...
 
{% if is_incremental() %}
    where change_time > (select max(entered_at) from {{ this }})
{% endif %}
```
 
The `change_time` column in `deal_changes` is the natural watermark. The main consideration is that late-arriving records (backfilled changes) would not be picked up — a lookback window of 3–7 days is recommended for safety.
 
### Source Freshness
 
Source freshness monitoring should be added to `sources.yml` to alert when source tables stop receiving new data:
 
```yaml
tables:
  - name: deal_changes
    loaded_at_field: loaded_at
    freshness:
      warn_after: {count: 1, period: day}
      error_after: {count: 2, period: day}
```
 
Running `dbt source freshness` as part of the daily pipeline will catch upstream load failures before they silently affect the report.
 
### Data Asset / Product Thinking
 
The current pipeline is scoped to a single report. To evolve it into a reusable data product:
 
- **`fct_pipedrive_funnelsteps` as a certified asset** — expose it as the official source of truth for all CRM funnel analytics, not just this report. Other teams can build additional reports on top without re-deriving funnel events.
- **`dim_deals` and `dim_sales_reps`** — adding these dimensions would unlock rep-level and deal-level funnel analysis (e.g. conversion rates per sales rep, average time in each stage).
- **Funnel conversion rates** — a companion report `rep_funnel_conversion_monthly` computing step-over-step conversion rates (`deals_count[step N+1] / deals_count[step N]`) would provide immediate analytical value.
- **Seed-driven configuration** — a `funnel_stage_mapping.csv` seed would allow business users to remap stages to funnel steps without touching SQL, improving maintainability.
 
### Semantic Layer
 
As the data product matures, a semantic layer (dbt Semantic Layer / MetricFlow) would allow business users to define metrics once and query them from any BI tool:
 
```yaml
metrics:
  - name: deals_entering_funnel_step
    label: Deals Entering Funnel Step
    model: ref('fct_pipedrive_funnelsteps')
    calculation_method: count_distinct
    expression: deal_id
    dimensions:
      - entry_month
      - funnel_step_name
      - funnel_step_number
```
 
This would make `deals_count` a first-class certified metric rather than a SQL expression repeated across reports, ensuring consistency across all downstream consumers.