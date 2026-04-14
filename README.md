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
2. [Technical Setup](#2-technical-setup)
3. [Business Requirements & Terminology](#3-business-requirements--terminology)
4. [Sales Funnel Definition (KPIs)](#4-sales-funnel-definition-kpis)
5. [Source Data Understanding — Pipedrive CRM](#5-source-data-understanding--pipedrive-crm)
6. [dbt Project Architecture](#6-dbt-project-architecture)
7. [Data Model Design (Layer by Layer)](#7-data-model-design-layer-by-layer)
8. [ERD — Conceptual Data Model](#8-erd--conceptual-data-model)
9. [Reporting Model Specification](#9-reporting-model-specification)
10. [Data Quality & Testing Strategy](#10-data-quality--testing-strategy)
11. [Macros & Reusability Strategy](#11-macros--reusability-strategy)
12. [Documentation Standards](#12-documentation-standards)
13. [Open Questions & Assumptions](#13-open-questions--assumptions)
14. [Delivery Checklist](#14-delivery-checklist)

---
 
## 1. Project Context
 
This take home assigment implements a **end-to-end analytics engineering pipeline** for a CRM data source (Pipedrive). The goal is to transform raw CRM data loaded into PostgreSQL into a clean, well-documented, and tested set of dbt models culminating in a **monthly sales funnel reporting model**.
 
The pipeline must be:
- **Maintainable** — clear layered architecture with separation of concerns
- **Scalable** — macro-driven, reusable logic across models
- **Trustworthy** — comprehensive data quality tests with a dedicated monitoring schema
- **Well-documented** — every column, model, and transformation decision is described

In this chapter we set some ground rules for our project structure and development guidelines to ensure that the project is consistent, easily understandable and well structured.

Since the tech stack is defined already (dbt-core, postgres), we can define how different processes inside the project look like.
- Our data pipeline will follow a medallion structure
  - source_ : This is our raw/source layer where the data arrives. In this layer, the data stays true to the source and only in an append only mode. In the future, a stored procedure can take care of adding a watermark/timestamp of when the data arrived in this layer so we can work with incremental loads.
  - stg_ : This is our staging layer. In this layer, minimum actions are performed on the data (e.g. deduplication, data type casts, and initial dq_checks)
  - int_ : The intermediate layer serves as our first computation heavy layer. Here we perform business logic implementations, joins and mappings to 
           create analytics ready models for the downstream
  - mart_ : Our mart follows a star schema pattern. This is intentionally done as our end goal is a report that should be simple to use without performing many joins across different facts. A single aggregated table is well supported by BI tools too and makes it easier for analysts/data scientists to work with them.

  - rep_ : Our reporting layer will consist of the actual reports that the end user sees. These should be simple selects on top of the mart models and no business logic should live here. Minor renaming of column names are acceptable but any calculation of KPI/metrices should be done in int_ or mart_.

  - monitoring_ : Since CRM is user centric, we must make sure that we are aware of missing data, invalid values etc. earlier in the process. monitoring is our layer for data quality checks and reports. We may use these to create both technical and business tests depending on use-cases throughout the pipeline.

- All models inside there respective layers (except of mart) must follow some basic naming conventions such as `layername_domain`
- All models must be linted using a linting tool. We use sqlfluff for this case.
- dbt docs must be generated and used as our interface to the documentation that lives in the project.
- Models throughout the pipeline should atleast be covered with uniqueness and not_null checks. Since the scope of this task contains data from CSVs, we can exclude freshness, volume tests.
- dbt contracts should be enforced throughout the project to ensure that handover between layers of data is agreed upon and there are no surprises.
- All dbt models should follow the similar structure
  - Define sources and references in separate CTEs on top
  - Create base/final CTEs depending on transformations/steps that is needed to be done.
  - In the end select from the final CTE.