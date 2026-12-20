-- ============================================================
-- 03_data_cleaning.sql  (Phase 3: Cleaning + star-schema build)
-- Output tables:  fact_customer, dim_contract, dim_payment_method,
--                 dim_internet_service, dim_tenure_group
-- View          : vw_customer_360 (fact + dims joined, used by analysis)
-- ============================================================
USE telco_churn;

-- ---------- Dimension tables (1 row per category) ----------
DROP VIEW  IF EXISTS vw_customer_360;
DROP TABLE IF EXISTS fact_customer;
DROP TABLE IF EXISTS dim_contract;
CREATE TABLE dim_contract (
    contract_id   TINYINT PRIMARY KEY,
    contract_type VARCHAR(20) NOT NULL,
    term_months   TINYINT NOT NULL
);
INSERT INTO dim_contract VALUES
 (1,'Month-to-month',1),(2,'One year',12),(3,'Two year',24);

DROP TABLE IF EXISTS dim_payment_method;
CREATE TABLE dim_payment_method (
    payment_method_id TINYINT PRIMARY KEY,
    payment_method    VARCHAR(40) NOT NULL,
    payment_type      VARCHAR(12) NOT NULL      -- Automatic / Manual
);
INSERT INTO dim_payment_method VALUES
 (1,'Electronic check','Manual'),
 (2,'Mailed check','Manual'),
 (3,'Bank transfer (automatic)','Automatic'),
 (4,'Credit card (automatic)','Automatic');

DROP TABLE IF EXISTS dim_internet_service;
CREATE TABLE dim_internet_service (
    internet_service_id TINYINT PRIMARY KEY,
    internet_service    VARCHAR(20) NOT NULL
);
INSERT INTO dim_internet_service VALUES (1,'DSL'),(2,'Fiber optic'),(3,'No');

DROP TABLE IF EXISTS dim_tenure_group;
CREATE TABLE dim_tenure_group (
    tenure_group_id TINYINT PRIMARY KEY,
    tenure_group    VARCHAR(20) NOT NULL,
    min_months      TINYINT NOT NULL,
    max_months      TINYINT NOT NULL
);
INSERT INTO dim_tenure_group VALUES
 (1,'0-12 months',0,12),(2,'13-24 months',13,24),
 (3,'25-48 months',25,48),(4,'49-72 months',49,72);

-- ---------- Fact table ----------
-- Decisions (also in docs/data_cleaning_documentation.md):
--  * Column names -> snake_case
--  * SeniorCitizen 0/1 -> kept as flag + readable label
--  * TotalCharges blank -> 0.00 and flagged (tenure 0 = not billed yet)
--  * 'No internet service' / 'No phone service' KEPT as own value (not same as 'No')
--  * Churn Yes/No -> churn_flag 1/0 (original text kept)
CREATE TABLE fact_customer AS
SELECT
    TRIM(r.customerID)                                   AS customer_id,
    TRIM(r.gender)                                       AS gender,
    CAST(r.SeniorCitizen AS UNSIGNED)                    AS senior_citizen_flag,
    CASE WHEN CAST(r.SeniorCitizen AS UNSIGNED)=1 THEN 'Senior Citizen' ELSE 'Non-Senior' END AS senior_citizen,
    TRIM(r.Partner)                                      AS partner,
    TRIM(r.Dependents)                                   AS dependents,
    CAST(r.tenure AS UNSIGNED)                           AS tenure_months,
    tg.tenure_group_id,
    TRIM(r.PhoneService)                                 AS phone_service,
    TRIM(r.MultipleLines)                                AS multiple_lines,
    ins.internet_service_id,
    TRIM(r.OnlineSecurity)                               AS online_security,
    TRIM(r.OnlineBackup)                                 AS online_backup,
    TRIM(r.DeviceProtection)                             AS device_protection,
    TRIM(r.TechSupport)                                  AS tech_support,
    TRIM(r.StreamingTV)                                  AS streaming_tv,
    TRIM(r.StreamingMovies)                              AS streaming_movies,
    dc.contract_id,
    TRIM(r.PaperlessBilling)                             AS paperless_billing,
    pm.payment_method_id,
    CAST(r.MonthlyCharges AS DECIMAL(10,2))              AS monthly_charges,
    CASE WHEN TRIM(r.TotalCharges)='' THEN 0.00
         ELSE CAST(r.TotalCharges AS DECIMAL(12,2)) END  AS total_charges,
    CASE WHEN TRIM(r.TotalCharges)='' THEN 1 ELSE 0 END  AS total_charges_imputed_flag,
    TRIM(r.Churn)                                        AS churn,
    CASE WHEN TRIM(r.Churn)='Yes' THEN 1 ELSE 0 END      AS churn_flag
FROM telco_raw r
JOIN dim_contract dc          ON dc.contract_type = TRIM(r.Contract)
JOIN dim_internet_service ins ON ins.internet_service = TRIM(r.InternetService)
JOIN dim_payment_method pm    ON pm.payment_method = TRIM(r.PaymentMethod)
JOIN dim_tenure_group tg      ON CAST(r.tenure AS UNSIGNED) BETWEEN tg.min_months AND tg.max_months;

ALTER TABLE fact_customer ADD PRIMARY KEY (customer_id);
ALTER TABLE fact_customer
    ADD COLUMN high_value_flag TINYINT NOT NULL DEFAULT 0,
    ADD COLUMN risk_score TINYINT NOT NULL DEFAULT 0,
    ADD COLUMN risk_segment VARCHAR(10) NULL;

-- High-value customer = monthly charges at or above the 75th percentile
SET @p75 = (
    SELECT MIN(monthly_charges) FROM (
        SELECT monthly_charges, CUME_DIST() OVER (ORDER BY monthly_charges) AS cd
        FROM fact_customer
    ) t WHERE cd >= 0.75
);
UPDATE fact_customer SET high_value_flag = (monthly_charges >= @p75);

-- Rule-based risk score (0-4): simple, explainable, NOT a predictive model.
--  +1 month-to-month | +1 tenure <= 12 months | +1 electronic check | +1 fibre optic
UPDATE fact_customer f
JOIN dim_contract c         ON c.contract_id = f.contract_id
JOIN dim_payment_method p   ON p.payment_method_id = f.payment_method_id
JOIN dim_internet_service i ON i.internet_service_id = f.internet_service_id
SET f.risk_score = (c.contract_type = 'Month-to-month')
                 + (f.tenure_months <= 12)
                 + (p.payment_method = 'Electronic check')
                 + (i.internet_service = 'Fiber optic');

UPDATE fact_customer
SET risk_segment = CASE WHEN risk_score >= 3 THEN 'High'
                        WHEN risk_score = 2  THEN 'Medium'
                        ELSE 'Low' END;

-- ---------- Analysis view ----------
CREATE OR REPLACE VIEW vw_customer_360 AS
SELECT f.*, c.contract_type, c.term_months,
       p.payment_method, p.payment_type,
       i.internet_service, g.tenure_group
FROM fact_customer f
JOIN dim_contract c         ON c.contract_id = f.contract_id
JOIN dim_payment_method p   ON p.payment_method_id = f.payment_method_id
JOIN dim_internet_service i ON i.internet_service_id = f.internet_service_id
JOIN dim_tenure_group g     ON g.tenure_group_id = f.tenure_group_id;

-- ---------- Validation: all three numbers must match ----------
SELECT (SELECT COUNT(*) FROM telco_raw)       AS raw_rows,
       (SELECT COUNT(*) FROM fact_customer)   AS fact_rows,
       (SELECT COUNT(*) FROM vw_customer_360) AS view_rows;
