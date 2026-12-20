-- ============================================================
-- 04_business_analysis_queries.sql  (Phase 4: SQL Analysis, MySQL 8.0)
-- Run after 01, 02 and 03. All queries use vw_customer_360.
-- Every query was executed on the IBM Telco dataset (7,043 rows);
-- the interpretation lines quote the actual results.
-- KPI definitions match the DAX measures in powerbi/dax_measures.md.
-- ============================================================
USE telco_churn;


-- ------------------------------------------------------------
-- Q01. Total customers
-- Business question : How many customers are in the customer base?
-- Concepts          : Aggregate, View/JOIN
-- Explanation       : COUNT(DISTINCT) on the primary key guarantees one count per customer even if duplicates ever appear.
-- Expected output   : 1 row: total_customers
-- Interpretation    : The customer base is 7,043 unique customers. This is the denominator for every rate in the project.
-- ------------------------------------------------------------
SELECT COUNT(DISTINCT customer_id) AS total_customers
FROM vw_customer_360;


-- ------------------------------------------------------------
-- Q02. Total churned customers
-- Business question : How many customers have left?
-- Concepts          : Aggregate
-- Explanation       : churn_flag is 1 for churned customers and 0 otherwise, so SUM equals the count of churners.
-- Expected output   : 1 row: churned_customers
-- Interpretation    : 1,869 customers have churned.
-- ------------------------------------------------------------
SELECT SUM(churn_flag) AS churned_customers
FROM vw_customer_360;


-- ------------------------------------------------------------
-- Q03. Overall churn rate
-- Business question : What percentage of the customer base has churned?
-- Concepts          : Aggregate
-- Explanation       : Churn Rate = Churned / Total x 100. This exact definition is reused in DAX.
-- Expected output   : 1 row: total_customers, churned_customers, churn_rate_pct
-- Interpretation    : The overall churn rate is 26.54%, which means roughly 1 in 4 customers in this dataset has left. This is the benchmark each segment is compared against.
-- ------------------------------------------------------------
SELECT COUNT(*) AS total_customers,
       SUM(churn_flag) AS churned_customers,
       ROUND(100 * SUM(churn_flag) / COUNT(*), 2) AS churn_rate_pct
FROM vw_customer_360;


-- ------------------------------------------------------------
-- Q04. Active customers and retention rate
-- Business question : How many customers remain, and what is the retention rate?
-- Concepts          : Aggregate, boolean expression
-- Explanation       : Active = Churn 'No'. Retention Rate = Active / Total x 100, so it equals 100 minus churn rate.
-- Expected output   : 1 row: active_customers, retention_rate_pct
-- Interpretation    : 5,174 customers remain (73.46% retention). Retention and churn always sum to 100%.
-- ------------------------------------------------------------
SELECT SUM(churn = 'No') AS active_customers,
       ROUND(100 * SUM(churn = 'No') / COUNT(*), 2) AS retention_rate_pct
FROM vw_customer_360;


-- ------------------------------------------------------------
-- Q05. Monthly recurring revenue (monthly charges)
-- Business question : What is the monthly billing base, how much is from active customers, and how much was tied to churned customers?
-- Concepts          : Aggregate, CASE WHEN
-- Explanation       : MonthlyCharges is a billing rate, not realised revenue. Current MRR is the sum for customers who have not churned. Conditional aggregation (CASE inside SUM) splits the base in one pass.
-- Expected output   : 1 row: four monetary/percentage columns
-- Interpretation    : Total monthly charges across all customers are 456,116.60. Active customers account for 316,985.75 of that, and customers who churned for 139,130.85 (30.50%). This is billing rate, not realised revenue, and the dataset has no dates, so no time trend can be drawn.
-- ------------------------------------------------------------
SELECT ROUND(SUM(monthly_charges), 2) AS monthly_charges_all_customers,
       ROUND(SUM(CASE WHEN churn = 'No'  THEN monthly_charges END), 2) AS current_mrr_active_customers,
       ROUND(SUM(CASE WHEN churn = 'Yes' THEN monthly_charges END), 2) AS monthly_charges_churned_customers,
       ROUND(100 * SUM(CASE WHEN churn = 'Yes' THEN monthly_charges END) / SUM(monthly_charges), 2) AS churned_share_pct
FROM vw_customer_360;


-- ------------------------------------------------------------
-- Q06. Revenue associated with churned customers
-- Business question : How much monthly and lifetime billing is associated with churned customers?
-- Concepts          : CTE, Aggregate
-- Explanation       : A CTE isolates churned customers. annualised_monthly_run_rate is simply monthly charges x 12 (an assumption that the bills would have continued), not realised loss. lifetime_billed_by_churned is what these customers actually paid before leaving.
-- Expected output   : 1 row: six metrics
-- Interpretation    : Churned customers were billing 139,130.85 per month, about 74.44 each. As a simple run-rate (x12) that is 1,669,570.20 per year, if those bills had continued (an assumption). They had already been billed 2,862,926.90 in total before leaving, after an average tenure of 18.0 months.
-- ------------------------------------------------------------
WITH churned AS (
    SELECT * FROM vw_customer_360 WHERE churn = 'Yes'
)
SELECT COUNT(*)                          AS churned_customers,
       ROUND(SUM(monthly_charges), 2)    AS monthly_charges_lost,
       ROUND(AVG(monthly_charges), 2)    AS avg_monthly_charge,
       ROUND(SUM(monthly_charges) * 12, 2) AS annualised_monthly_run_rate,
       ROUND(SUM(total_charges), 2)      AS lifetime_billed_by_churned,
       ROUND(AVG(tenure_months), 1)      AS avg_tenure_months
FROM churned;


-- ------------------------------------------------------------
-- Q07. Churn by gender
-- Business question : Does churn differ between male and female customers?
-- Concepts          : GROUP BY, Aggregate
-- Explanation       : AVG of a 0/1 flag is the proportion that churned, a compact way to get churn rate per group.
-- Expected output   : 2 rows: gender, customers, churned, churn_rate_pct
-- Interpretation    : Churn is 26.92% for female and 26.16% for male customers, a gap of under 1 percentage point. Gender shows almost no association with churn here, so it should not drive retention targeting.
-- ------------------------------------------------------------
SELECT gender,
       COUNT(*) AS customers,
       SUM(churn_flag) AS churned,
       ROUND(100 * AVG(churn_flag), 2) AS churn_rate_pct
FROM vw_customer_360
GROUP BY gender
ORDER BY churn_rate_pct DESC;


-- ------------------------------------------------------------
-- Q08. Churn by senior citizen status
-- Business question : Are senior citizens more likely to churn?
-- Concepts          : GROUP BY
-- Explanation       : Compares the two groups and also shows their average bill, since differences may relate to plan type rather than age.
-- Expected output   : 2 rows: senior_citizen, customers, churned, churn_rate_pct, avg_monthly_charges
-- Interpretation    : Senior citizens churn at 41.68% versus 23.61% for non-seniors, and they also pay more on average (79.82 vs 61.85). Seniors are 1,142 customers, 16% of the base but 476 of the 1,869 churners. Part of the gap may reflect plan type (see fibre analysis in docs).
-- ------------------------------------------------------------
SELECT senior_citizen,
       COUNT(*) AS customers,
       SUM(churn_flag) AS churned,
       ROUND(100 * AVG(churn_flag), 2) AS churn_rate_pct,
       ROUND(AVG(monthly_charges), 2) AS avg_monthly_charges
FROM vw_customer_360
GROUP BY senior_citizen
ORDER BY churn_rate_pct DESC;


-- ------------------------------------------------------------
-- Q09. Churn by contract type
-- Business question : Which contract types lose the most customers, and how much of total churn does each contribute?
-- Concepts          : GROUP BY, Window function
-- Explanation       : SUM(SUM(churn_flag)) OVER () is a window function over the grouped result: it gives total churners so each row's contribution can be shown as a percentage.
-- Expected output   : 3 rows: contract_type, customers, churned, churn_rate_pct, share_of_all_churn_pct
-- Interpretation    : Month-to-month customers churn at 42.71%, one-year at 11.27% and two-year at 2.83%. Month-to-month customers make up 88.55% of all churn. Contract type shows the strongest association with churn in this dataset.
-- ------------------------------------------------------------
SELECT contract_type,
       COUNT(*) AS customers,
       SUM(churn_flag) AS churned,
       ROUND(100 * AVG(churn_flag), 2) AS churn_rate_pct,
       ROUND(100 * SUM(churn_flag) / SUM(SUM(churn_flag)) OVER (), 2) AS share_of_all_churn_pct
FROM vw_customer_360
GROUP BY contract_type
ORDER BY churn_rate_pct DESC;


-- ------------------------------------------------------------
-- Q10. Churn by payment method
-- Business question : Which payment methods are associated with higher churn?
-- Concepts          : JOIN (via view), GROUP BY
-- Explanation       : payment_type (Automatic vs Manual) comes from the dim_payment_method table through the view's JOIN.
-- Expected output   : 4 rows: payment_method, payment_type, customers, churned, churn_rate_pct
-- Interpretation    : Electronic check customers churn at 45.29%, about 2.5-3x the rate of the other three methods (15.24%-19.11%). Both automatic methods are lowest. This is an association: payment method may reflect other customer traits and not be a cause.
-- ------------------------------------------------------------
SELECT payment_method, payment_type,
       COUNT(*) AS customers,
       SUM(churn_flag) AS churned,
       ROUND(100 * AVG(churn_flag), 2) AS churn_rate_pct
FROM vw_customer_360
GROUP BY payment_method, payment_type
ORDER BY churn_rate_pct DESC;


-- ------------------------------------------------------------
-- Q11. Churn by internet service
-- Business question : Does churn differ across DSL, Fiber optic and no internet?
-- Concepts          : GROUP BY, JOIN (via view)
-- Explanation       : Average monthly charge is included because fibre plans tend to cost more, which is a confounder when reading churn.
-- Expected output   : 3 rows: internet_service, customers, churned, churn_rate_pct, avg_monthly_charges
-- Interpretation    : Fibre optic customers churn at 41.89% versus 18.96% for DSL and 7.40% for customers with no internet. Fibre customers also pay the most (91.50 on average), so price, service quality or competition could all be involved. The data cannot tell which.
-- ------------------------------------------------------------
SELECT internet_service,
       COUNT(*) AS customers,
       SUM(churn_flag) AS churned,
       ROUND(100 * AVG(churn_flag), 2) AS churn_rate_pct,
       ROUND(AVG(monthly_charges), 2) AS avg_monthly_charges
FROM vw_customer_360
GROUP BY internet_service
ORDER BY churn_rate_pct DESC;


-- ------------------------------------------------------------
-- Q12. Churn by tenure group
-- Business question : How does churn change with customer tenure?
-- Concepts          : GROUP BY, dimension join
-- Explanation       : Grouping by tenure_group_id keeps the bands in chronological order instead of alphabetical.
-- Expected output   : 4 rows: tenure_group, customers, churned, churn_rate_pct
-- Interpretation    : Churn falls steadily with tenure: 47.44% in the first 12 months, 28.71% for 13-24, 20.39% for 25-48 and 9.51% for 49-72 months. The first year is the highest-risk period (1,037 of the 1,869 churners left in it).
-- ------------------------------------------------------------
SELECT tenure_group,
       COUNT(*) AS customers,
       SUM(churn_flag) AS churned,
       ROUND(100 * AVG(churn_flag), 2) AS churn_rate_pct
FROM vw_customer_360
GROUP BY tenure_group_id, tenure_group
ORDER BY tenure_group_id;


-- ------------------------------------------------------------
-- Q13. Average monthly charges
-- Business question : What is the average monthly bill overall and for churned vs active customers?
-- Concepts          : Aggregate, ROLLUP
-- Explanation       : WITH ROLLUP adds a grand-total row; COALESCE labels it.
-- Expected output   : 3 rows: Yes, No, All customers
-- Interpretation    : Churned customers paid more per month on average (74.44) than active customers (61.27); overall average is 64.76. Customers who leave are, on average, higher-paying.
-- ------------------------------------------------------------
SELECT COALESCE(churn, 'All customers') AS customer_status,
       COUNT(*) AS customers,
       ROUND(AVG(monthly_charges), 2) AS avg_monthly_charges
FROM vw_customer_360
GROUP BY churn WITH ROLLUP;


-- ------------------------------------------------------------
-- Q14. High-value customers: churn and revenue
-- Business question : Among high-value customers (top 25% by monthly charges), how does churn compare with everyone else?
-- Concepts          : CTE, Window function, Subquery, CROSS JOIN
-- Explanation       : CUME_DIST() gives the cumulative position of each charge; the smallest charge at or above 0.75 is the 75th percentile cut-off (MySQL has no PERCENTILE_CONT). It is stored as high_value_flag in fact_customer so Power BI uses the same definition.
-- Expected output   : 2 rows: value_tier, customers, churned, churn_rate_pct, monthly_charges_churned
-- Interpretation    : High-value customers (monthly charges of 89.85 or more, top 25%, 1,771 customers) churn at 32.75% versus 24.45% for others. The 580 high-value churners account for 57,683.45 of monthly charges, about 41% of all monthly charges tied to churn from just a quarter of the base.
-- ------------------------------------------------------------
WITH threshold AS (
    SELECT MIN(monthly_charges) AS p75
    FROM (
        SELECT monthly_charges,
               CUME_DIST() OVER (ORDER BY monthly_charges) AS cd
        FROM vw_customer_360
    ) t
    WHERE cd >= 0.75
)
SELECT CASE WHEN v.monthly_charges >= t.p75 THEN 'High value (top 25%)' ELSE 'Other customers' END AS value_tier,
       COUNT(*) AS customers,
       SUM(v.churn_flag) AS churned,
       ROUND(100 * AVG(v.churn_flag), 2) AS churn_rate_pct,
       ROUND(SUM(CASE WHEN v.churn = 'Yes' THEN v.monthly_charges END), 2) AS monthly_charges_churned
FROM vw_customer_360 v
CROSS JOIN threshold t
GROUP BY value_tier
ORDER BY churn_rate_pct DESC;


-- ------------------------------------------------------------
-- Q14b. Top 10 churned high-value customers
-- Business question : Which high-value customers churned with the highest bills (for win-back review)?
-- Concepts          : Filtering, ORDER BY
-- Explanation       : A list a retention team could use for win-back outreach.
-- Expected output   : 10 rows: customer_id and key attributes
-- Interpretation    : These are churned customers with the highest bills. All ten are on fibre optic; several were long-tenure customers on one- or two-year contracts, so contract alone does not fully protect against churn. A win-back review could start here.
-- ------------------------------------------------------------
SELECT customer_id, contract_type, tenure_months, internet_service, payment_method, monthly_charges
FROM vw_customer_360
WHERE churn = 'Yes' AND high_value_flag = 1
ORDER BY monthly_charges DESC, tenure_months DESC
LIMIT 10;


-- ------------------------------------------------------------
-- Q15. Month-to-month customers
-- Business question : How large is the month-to-month base and how does it behave?
-- Concepts          : Subquery, Aggregate
-- Explanation       : Scalar subqueries supply the whole-base totals so shares are computed in one statement.
-- Expected output   : 1 row: seven metrics
-- Interpretation    : 3,875 customers (55.02% of the base) are month-to-month and they produce 88.55% of all churners. 1,994 of them are in their first 12 months. This is the single largest retention target.
-- ------------------------------------------------------------
SELECT COUNT(*) AS m2m_customers,
       ROUND(100 * COUNT(*) / (SELECT COUNT(*) FROM vw_customer_360), 2) AS pct_of_customer_base,
       SUM(churn_flag) AS churned,
       ROUND(100 * AVG(churn_flag), 2) AS churn_rate_pct,
       ROUND(100 * SUM(churn_flag) / (SELECT SUM(churn_flag) FROM vw_customer_360), 2) AS pct_of_all_churners,
       SUM(tenure_months <= 12) AS in_first_12_months,
       ROUND(SUM(monthly_charges), 2) AS monthly_charges_total
FROM vw_customer_360
WHERE contract_type = 'Month-to-month';


-- ------------------------------------------------------------
-- Q16. Service-wise churn analysis
-- Business question : For each service, do customers who have it churn less or more than those who do not?
-- Concepts          : Subquery, UNION ALL, GROUP BY
-- Explanation       : UNION ALL reshapes wide service columns into one long table. 'No internet service' / 'No phone service' are excluded because those customers cannot choose the service; treating them as 'No' would mislead.
-- Expected output   : 16 rows: service, service_status, customers, churned, churn_rate_pct
-- Interpretation    : Customers with Online Security (14.61% vs 41.77%), Tech Support (15.17% vs 41.64%), Online Backup and Device Protection churn much less than those without. Streaming services show small differences (about 30% vs 33-34%), and phone service and multiple lines show little difference. These are associations: add-on customers may be more engaged or on longer contracts.
-- ------------------------------------------------------------
SELECT service, service_status,
       COUNT(*) AS customers,
       SUM(churn_flag) AS churned,
       ROUND(100 * AVG(churn_flag), 2) AS churn_rate_pct
FROM (
    SELECT 'Phone Service'    AS service, phone_service    AS service_status, churn_flag FROM vw_customer_360
    UNION ALL SELECT 'Multiple Lines',    multiple_lines,    churn_flag FROM vw_customer_360
    UNION ALL SELECT 'Online Security',   online_security,   churn_flag FROM vw_customer_360
    UNION ALL SELECT 'Online Backup',     online_backup,     churn_flag FROM vw_customer_360
    UNION ALL SELECT 'Device Protection', device_protection, churn_flag FROM vw_customer_360
    UNION ALL SELECT 'Tech Support',      tech_support,      churn_flag FROM vw_customer_360
    UNION ALL SELECT 'Streaming TV',      streaming_tv,      churn_flag FROM vw_customer_360
    UNION ALL SELECT 'Streaming Movies',  streaming_movies,  churn_flag FROM vw_customer_360
) s
WHERE service_status IN ('Yes', 'No')
GROUP BY service, service_status
ORDER BY service, service_status;


-- ------------------------------------------------------------
-- Q17. Customer segmentation
-- Business question : How do customers split into behaviour-based segments, and how does each perform?
-- Concepts          : CTE, CASE WHEN
-- Explanation       : A CASE expression inside a CTE defines mutually exclusive segments from contract and tenure, the two variables that appear most useful for retention targeting.
-- Expected output   : 4 rows: segment, customers, churned, churn_rate_pct, avg_monthly_charges
-- Interpretation    : New month-to-month customers (up to 12 months) churn at 51.35%, established month-to-month at 33.55%, one-year at 11.27% and two-year at 2.83%. The 1,994 new month-to-month customers alone produce 1,024 of the 1,869 churners.
-- ------------------------------------------------------------
WITH segmented AS (
    SELECT *,
           CASE WHEN contract_type = 'Month-to-month' AND tenure_months <= 12 THEN '1. New month-to-month (<=12m)'
                WHEN contract_type = 'Month-to-month'                         THEN '2. Established month-to-month (>12m)'
                WHEN contract_type = 'One year'                               THEN '3. One-year contract'
                ELSE                                                               '4. Two-year contract'
           END AS segment
    FROM vw_customer_360
)
SELECT segment,
       COUNT(*) AS customers,
       SUM(churn_flag) AS churned,
       ROUND(100 * AVG(churn_flag), 2) AS churn_rate_pct,
       ROUND(AVG(monthly_charges), 2) AS avg_monthly_charges
FROM segmented
GROUP BY segment
ORDER BY segment;


-- ------------------------------------------------------------
-- Q18. Revenue contribution by contract
-- Business question : Which contract types contribute most of the monthly billing, and how much of it is tied to churn?
-- Concepts          : Window function, Aggregate
-- Explanation       : A window SUM over the grouped totals gives each contract's share of the whole billing base.
-- Expected output   : 3 rows: contract_type, customers, monthly_charges, share, avg, churned monthly charges
-- Interpretation    : Month-to-month contracts carry 56.41% of monthly charges, and 120,847.10 of the 139,130.85 tied to churned customers sits there (about 87%). Two-year contracts carry 22.58% of charges but only 4,165.30 is tied to churners.
-- ------------------------------------------------------------
SELECT contract_type,
       COUNT(*) AS customers,
       ROUND(SUM(monthly_charges), 2) AS monthly_charges,
       ROUND(100 * SUM(monthly_charges) / SUM(SUM(monthly_charges)) OVER (), 2) AS share_of_monthly_charges_pct,
       ROUND(AVG(monthly_charges), 2) AS avg_monthly_charges,
       ROUND(SUM(CASE WHEN churn = 'Yes' THEN monthly_charges END), 2) AS monthly_charges_churned
FROM vw_customer_360
GROUP BY contract_type
ORDER BY monthly_charges DESC;


-- ------------------------------------------------------------
-- Q19. Rank customer segments by churn rate
-- Business question : Which contract x tenure segments have the highest churn rate?
-- Concepts          : CTE, RANK, DENSE_RANK, HAVING
-- Explanation       : HAVING COUNT(*) >= 50 removes segments too small for a reliable rate. RANK leaves gaps after ties; DENSE_RANK does not. Here the two happen to agree because there is no tie before the last rank; they diverge when ties occur earlier in the list.
-- Expected output   : One row per qualifying segment: contract_type, tenure_group, customers, churned, churn_rate_pct, ranks
-- Interpretation    : Month-to-month customers in their first 12 months rank first at 51.35%. Every month-to-month segment ranks above every one-year or two-year segment. Two-year segments with 0 churn are small (68 and 90 customers), so those rates are less reliable. The two 0% segments tie at rank 11 in both RANK and DENSE_RANK.
-- ------------------------------------------------------------
WITH seg AS (
    SELECT contract_type, tenure_group, tenure_group_id,
           COUNT(*) AS customers,
           SUM(churn_flag) AS churned
    FROM vw_customer_360
    GROUP BY contract_type, tenure_group, tenure_group_id
    HAVING COUNT(*) >= 50
)
SELECT contract_type, tenure_group, customers, churned,
       ROUND(100 * churned / customers, 2) AS churn_rate_pct,
       RANK()       OVER (ORDER BY churned / customers DESC) AS churn_rank,
       DENSE_RANK() OVER (ORDER BY ROUND(100 * churned / customers, 0) DESC) AS dense_rank_whole_pct
FROM seg
ORDER BY churn_rank;


-- ------------------------------------------------------------
-- Q20. Segments requiring retention strategies
-- Business question : Which segments churn above the company average and carry the most monthly charges lost, so retention effort goes where it matters most?
-- Concepts          : CTE, Subquery logic, DENSE_RANK, CROSS JOIN
-- Explanation       : Two filters define a priority segment: churn above company average AND at least 100 customers. Ranking by monthly charges tied to churners puts business impact ahead of rate alone.
-- Expected output   : Up to 10 rows: segment attributes, rates, churned monthly charges, priority_rank
-- Interpretation    : Five segments exceed the 26.54% company rate with at least 100 customers. The top priority is month-to-month, fibre, first 12 months: 916 customers, 70.20% churn and 53,178.30 of monthly charges tied to churners, about 38% of the company total. Month-to-month fibre customers in the 13-24 and 25-48 month bands follow.
-- ------------------------------------------------------------
WITH overall AS (
    SELECT AVG(churn_flag) AS overall_rate FROM vw_customer_360
),
seg AS (
    SELECT contract_type, tenure_group, internet_service,
           COUNT(*) AS customers,
           SUM(churn_flag) AS churned,
           AVG(churn_flag) AS churn_rate,
           SUM(CASE WHEN churn = 'Yes' THEN monthly_charges ELSE 0 END) AS churned_monthly_charges
    FROM vw_customer_360
    GROUP BY contract_type, tenure_group, internet_service
    HAVING COUNT(*) >= 100
)
SELECT s.contract_type, s.tenure_group, s.internet_service,
       s.customers, s.churned,
       ROUND(100 * s.churn_rate, 2)  AS churn_rate_pct,
       ROUND(100 * o.overall_rate, 2) AS company_churn_rate_pct,
       ROUND(s.churned_monthly_charges, 2) AS churned_monthly_charges,
       DENSE_RANK() OVER (ORDER BY s.churned_monthly_charges DESC) AS priority_rank
FROM seg s
CROSS JOIN overall o
WHERE s.churn_rate > o.overall_rate
ORDER BY priority_rank
LIMIT 10;


-- ------------------------------------------------------------
-- Q21. Rule-based risk segments
-- Business question : Does the simple risk score separate high-churn from low-churn customers?
-- Concepts          : GROUP BY, CASE logic
-- Explanation       : The score adds one point each for month-to-month, tenure up to 12 months, electronic check and fibre optic. It is descriptive and built on this same data, so it shows association, not predictive accuracy.
-- Expected output   : 3 rows: risk_segment, customers, churned, churn_rate_pct, monthly_charges, monthly_charges_churned
-- Interpretation    : The simple rule-based score separates customers well in this data: High 59.25%, Medium 28.71%, Low 6.35% churn. The High segment (1,919 customers) holds 90,936.60 of churned monthly charges. Because the score was designed using these same variables, this shows the segments describe the data, not that it would predict churn on new customers.
-- ------------------------------------------------------------
SELECT risk_segment,
       COUNT(*) AS customers,
       SUM(churn_flag) AS churned,
       ROUND(100 * AVG(churn_flag), 2) AS churn_rate_pct,
       ROUND(SUM(monthly_charges), 2) AS monthly_charges,
       ROUND(SUM(CASE WHEN churn = 'Yes' THEN monthly_charges END), 2) AS monthly_charges_churned
FROM vw_customer_360
GROUP BY risk_segment
ORDER BY FIELD(risk_segment, 'High', 'Medium', 'Low');


-- ------------------------------------------------------------
-- Q22. Protective add-on services and churn
-- Business question : Do customers with more security/support add-ons churn less? (internet customers only)
-- Concepts          : Subquery, boolean arithmetic
-- Explanation       : Counts how many of four protective add-ons each internet customer has. This is an association: customers who take add-ons may also differ in other ways (for example contract length).
-- Expected output   : 5 rows: addon_count (0-4), customers, churned, churn_rate_pct
-- Interpretation    : Among internet customers, churn drops from 56.67% with no protective add-ons to 5.32% with all four. This is a strong association. It does not prove that selling add-ons would reduce churn, since customers who choose add-ons may differ in other ways (for example contract length and engagement).
-- ------------------------------------------------------------
SELECT addon_count,
       COUNT(*) AS customers,
       SUM(churn_flag) AS churned,
       ROUND(100 * AVG(churn_flag), 2) AS churn_rate_pct
FROM (
    SELECT churn_flag,
           (online_security = 'Yes') + (online_backup = 'Yes')
         + (device_protection = 'Yes') + (tech_support = 'Yes') AS addon_count
    FROM vw_customer_360
    WHERE internet_service <> 'No'
) x
GROUP BY addon_count
ORDER BY addon_count;
