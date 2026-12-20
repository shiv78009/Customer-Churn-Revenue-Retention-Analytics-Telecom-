# Customer-Churn-Revenue-Retention-Analytics-Telecom-
Business problem  A telecom company is losing customers and the recurring monthly billing attached to them. Management does not know who is leaving, which segments are most at risk, how much monthly billing is tied to churned customers, or where retention effort should start.  
Objectives
Measure overall churn and retention.
Identify customer segments with high churn (contract, tenure, payment method, internet service, services, demographics).
Quantify monthly charges associated with churned customers.
Recommend data-driven retention actions that can be tested.
Tools used
Tool	Purpose
MySQL 8	Data profiling, cleaning, star schema, 23 business queries
Excel	Initial exploration and validation (pivots, duplicate and blank checks)
Power Query	Data type checks and cleaning steps
Power BI	Data model and interactive dashboard
DAX	KPI measures and segment comparisons
GitHub	Documentation and portfolio
Dataset

IBM Telco Customer Churn sample dataset (also on Kaggle: blastchar/telco-customer-churn). One row per customer: demographics, services, contract, billing, tenure and a Churn flag. Raw file: data/raw/Telco-Customer-Churn.csv.

Approach
Business understanding: problem, objectives, stakeholders, KPI definitions (docs/01_business_understanding.md).
Data understanding: column dictionary and quality checks in SQL (docs/02_data_understanding.md).
Data cleaning: decisions and reasoning (docs/data_cleaning_documentation.md).
SQL analysis: 23 queries using JOINs, CTEs, subqueries, window functions, RANK / DENSE_RANK and conditional aggregation.
Power BI model and DAX: star schema, measures reconciled with SQL.
Dashboard: four pages, one message each.
Insights and recommendations: written with correlation versus causation in mind.
Data quality findings
Check	Result
Rows / unique customers	7,043 / 7,043 (no duplicates)
Blank TotalCharges	11 rows, all customers with tenure 0 (not yet billed). Set to 0 and flagged
SeniorCitizen	Stored as 0/1, given a readable label
"No internet service" / "No phone service"	Kept as their own value, not merged into "No"
Data model (star schema)

fact_customer (7,043 rows) joined many-to-one to dim_contract, dim_payment_method, dim_internet_service and dim_tenure_group. There is no calendar table because the dataset contains no dates.

KPI definitions (same in SQL and DAX)
KPI	Definition
Churn Rate %	Churned customers / Total customers
Retention Rate %	Active customers / Total customers
Monthly Charges	Sum of MonthlyCharges (a billing rate, not realised revenue)
Monthly Charges - Churned	Sum of MonthlyCharges where Churn = Yes
High-value customer	Monthly charges in the top 25% (89.85 or more)
Risk segment	Rule-based score (month-to-month, first-year tenure, electronic check, fibre). Descriptive only, not a prediction model
Dashboard pages
Page	Question it answers
1. Executive Overview	How big is the churn problem?
2. Customer Behaviour	Who churns, and under what circumstances?
3. Revenue Analysis	How much monthly billing is tied to churn, and where?
4. Retention Strategy	Which segments should retention effort target first?
Key findings

All figures come from this dataset. They are associations, not proven causes.

Finding	Result
Overall churn	26.54% (1,869 of 7,043); retention 73.46%
Contract type	Month-to-month 42.71%, one-year 11.27%, two-year 2.83%. Month-to-month customers produce 88.55% of all churn
Tenure	47.44% churn in the first 12 months, falling to 9.51% at 49-72 months
Internet service	Fibre optic 41.89% vs DSL 18.96%
Payment method	Electronic check 45.29% vs 15.24%-19.11% for other methods
Add-on services	Churn falls from 56.67% (no add-ons) to 5.32% (all four) among internet customers
Monthly charges	30.50% (139,130.85 of 456,116.60) are tied to churned customers; month-to-month holds about 87% of that
High-value customers	Churn 32.75% vs 24.45% for other customers
Priority segment	Month-to-month + fibre + first 12 months: 916 customers, 70.20% churn, about 38% of the monthly charges tied to churn
Gender	No meaningful difference (26.92% vs 26.16%)
Business recommendations

Each recommendation should be tested (for example with a holdout group). This analysis does not prove that any action reduces churn.

Pilot month-to-month to 12-month plan offers for customers in months 3-12.
Build a first-year onboarding programme for new fibre customers.
Test an autopay incentive for electronic-check payers.
A/B test a Tech Support / Online Security bundle for at-risk internet customers.
Review fibre pricing and service quality with Product and Network teams, using data not in this dataset.
Repository structure
telco-customer-churn-analytics/
├── data/
│   ├── raw/                       original CSV
│   └── processed/                 star-schema CSVs used by Power BI
├── sql/
│   ├── 01_create_raw_table.sql
│   ├── 02_data_quality_checks.sql
│   ├── 03_data_cleaning.sql       fact + dimension tables, analysis view
│   └── 04_business_analysis_queries.sql   23 queries
├── powerbi/
│   ├── churn_dashboard.pbix
│   ├── data_model.md
│   ├── dax_measures.md
│   ├── dashboard_design.md
│   └── powerquery_cleaning.m
├── docs/
│   ├── 01_business_understanding.md
│   ├── 02_data_understanding.md
│   ├── data_cleaning_documentation.md
│   ├── sql_query_results.md       actual query outputs
│   ├── business_insights.md
│   └── interview_preparation.md
├── screenshots/
└── README.md
How to reproduce

SQL (MySQL 8)

Start the client with local infile enabled: mysql --local-infile=1 -u root -p.
Run, in order: source sql/01_create_raw_table.sql; then 02, 03 and 04.
03 ends with a check: raw, fact and view row counts should all be 7043.

Power BI

Open powerbi/churn_dashboard.pbix in Power BI Desktop (Windows).
If prompted, update the data source path: Home > Transform data > Data source settings > Change source, and point to data/processed/.
KPI values with no filters should be: 7,043 customers, 1,869 churned, 26.54% churn, 456,116.60 monthly charges. Full list in powerbi/dax_measures.md.
Limitations
The dataset is a single snapshot with no dates, so there is no trend, seasonality or time-to-churn analysis.
MonthlyCharges is a billing rate. Realised revenue and margin are unknown.
No churn-reason, complaint, support or competitor data.
Contract, tenure, fibre and payment method overlap, so single-factor rates should not be added together.
The risk segment is built from the same data it describes, so it shows association rather than predictive accuracy.
Skills demonstrated

SQL (CTEs, window functions, RANK / DENSE_RANK, subqueries, joins, conditional aggregation) | data cleaning and validation | star-schema modelling | DAX and filter context | dashboard design | business storytelling | separating correlation from causation

Author

Shivansh | Data Analytics | GitHub: shiv78009
