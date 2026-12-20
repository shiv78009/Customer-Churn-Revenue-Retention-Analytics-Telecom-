-- ============================================================
-- 01_create_raw_table.sql
-- Purpose : Create database + staging table (all columns as text)
-- Why     : Loading everything as VARCHAR avoids import failures
--           (e.g. blank TotalCharges) and lets us profile the data
--           exactly as received before any transformation.
-- ============================================================
CREATE DATABASE IF NOT EXISTS telco_churn;
USE telco_churn;

DROP TABLE IF EXISTS telco_raw;
CREATE TABLE telco_raw (
    customerID       VARCHAR(20),
    gender           VARCHAR(10),
    SeniorCitizen    VARCHAR(5),
    Partner          VARCHAR(5),
    Dependents       VARCHAR(5),
    tenure           VARCHAR(10),
    PhoneService     VARCHAR(5),
    MultipleLines    VARCHAR(30),
    InternetService  VARCHAR(20),
    OnlineSecurity   VARCHAR(30),
    OnlineBackup     VARCHAR(30),
    DeviceProtection VARCHAR(30),
    TechSupport      VARCHAR(30),
    StreamingTV      VARCHAR(30),
    StreamingMovies  VARCHAR(30),
    Contract         VARCHAR(20),
    PaperlessBilling VARCHAR(5),
    PaymentMethod    VARCHAR(40),
    MonthlyCharges   VARCHAR(15),
    TotalCharges     VARCHAR(15),
    Churn            VARCHAR(5)
);

-- Load the CSV (adjust the path). Requires local_infile enabled:
--   mysql --local-infile=1 -u root -p
-- Alternative: MySQL Workbench > Table Data Import Wizard.
LOAD DATA LOCAL INFILE 'data/raw/Telco-Customer-Churn.csv'
INTO TABLE telco_raw
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;
