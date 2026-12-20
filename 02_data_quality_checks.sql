-- ============================================================
-- 02_data_quality_checks.sql  (Phase 2: Data Understanding)
-- Run against telco_raw BEFORE cleaning.
-- ============================================================
USE telco_churn;

-- 1. Row count vs distinct customers (duplicate check)
SELECT COUNT(*) AS total_rows, COUNT(DISTINCT customerID) AS unique_customers
FROM telco_raw;

-- 2. Blank / NULL check on key columns
SELECT
  SUM(TRIM(TotalCharges)   = '' OR TotalCharges   IS NULL) AS blank_totalcharges,
  SUM(TRIM(MonthlyCharges) = '' OR MonthlyCharges IS NULL) AS blank_monthlycharges,
  SUM(TRIM(tenure)         = '' OR tenure         IS NULL) AS blank_tenure,
  SUM(TRIM(Churn)          = '' OR Churn          IS NULL) AS blank_churn
FROM telco_raw;

-- 3. Investigate the rows with blank TotalCharges
SELECT customerID, tenure, MonthlyCharges, TotalCharges, Churn, Contract
FROM telco_raw
WHERE TRIM(TotalCharges) = '';

-- 4. Distinct values per categorical column (inconsistency check)
SELECT 'Churn' AS col, Churn AS val, COUNT(*) AS n FROM telco_raw GROUP BY Churn
UNION ALL SELECT 'gender', gender, COUNT(*) FROM telco_raw GROUP BY gender
UNION ALL SELECT 'SeniorCitizen', SeniorCitizen, COUNT(*) FROM telco_raw GROUP BY SeniorCitizen
UNION ALL SELECT 'Partner', Partner, COUNT(*) FROM telco_raw GROUP BY Partner
UNION ALL SELECT 'Dependents', Dependents, COUNT(*) FROM telco_raw GROUP BY Dependents
UNION ALL SELECT 'PhoneService', PhoneService, COUNT(*) FROM telco_raw GROUP BY PhoneService
UNION ALL SELECT 'MultipleLines', MultipleLines, COUNT(*) FROM telco_raw GROUP BY MultipleLines
UNION ALL SELECT 'InternetService', InternetService, COUNT(*) FROM telco_raw GROUP BY InternetService
UNION ALL SELECT 'OnlineSecurity', OnlineSecurity, COUNT(*) FROM telco_raw GROUP BY OnlineSecurity
UNION ALL SELECT 'OnlineBackup', OnlineBackup, COUNT(*) FROM telco_raw GROUP BY OnlineBackup
UNION ALL SELECT 'DeviceProtection', DeviceProtection, COUNT(*) FROM telco_raw GROUP BY DeviceProtection
UNION ALL SELECT 'TechSupport', TechSupport, COUNT(*) FROM telco_raw GROUP BY TechSupport
UNION ALL SELECT 'StreamingTV', StreamingTV, COUNT(*) FROM telco_raw GROUP BY StreamingTV
UNION ALL SELECT 'StreamingMovies', StreamingMovies, COUNT(*) FROM telco_raw GROUP BY StreamingMovies
UNION ALL SELECT 'Contract', Contract, COUNT(*) FROM telco_raw GROUP BY Contract
UNION ALL SELECT 'PaperlessBilling', PaperlessBilling, COUNT(*) FROM telco_raw GROUP BY PaperlessBilling
UNION ALL SELECT 'PaymentMethod', PaymentMethod, COUNT(*) FROM telco_raw GROUP BY PaymentMethod
ORDER BY col, val;

-- 5. Numeric ranges (blanks excluded)
SELECT MIN(CAST(tenure AS UNSIGNED)) AS min_tenure,
       MAX(CAST(tenure AS UNSIGNED)) AS max_tenure,
       MIN(CAST(MonthlyCharges AS DECIMAL(10,2))) AS min_monthly,
       MAX(CAST(MonthlyCharges AS DECIMAL(10,2))) AS max_monthly,
       MIN(CAST(NULLIF(TRIM(TotalCharges),'') AS DECIMAL(12,2))) AS min_total,
       MAX(CAST(NULLIF(TRIM(TotalCharges),'') AS DECIMAL(12,2))) AS max_total
FROM telco_raw;

-- 6. Logical consistency: TotalCharges should be roughly tenure x MonthlyCharges
--    (not exact: price changes, discounts). Large gaps are worth a look.
SELECT COUNT(*) AS rows_with_gt_50pct_gap
FROM telco_raw
WHERE TRIM(TotalCharges) <> ''
  AND CAST(tenure AS UNSIGNED) > 0
  AND ABS(CAST(TotalCharges AS DECIMAL(12,2)) - CAST(tenure AS UNSIGNED)*CAST(MonthlyCharges AS DECIMAL(10,2)))
      > 0.5 * CAST(tenure AS UNSIGNED)*CAST(MonthlyCharges AS DECIMAL(10,2));

-- 7. Whitespace issues
SELECT SUM(customerID <> TRIM(customerID)) AS id_whitespace,
       SUM(Contract <> TRIM(Contract))     AS contract_whitespace,
       SUM(PaymentMethod <> TRIM(PaymentMethod)) AS payment_whitespace
FROM telco_raw;
