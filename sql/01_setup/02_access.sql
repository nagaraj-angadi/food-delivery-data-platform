-- ------------------------------------------------------------
-- Step 5: warehouse, credit limit, role and service user
-- ------------------------------------------------------------
-- dbt and Airflow use this user with a key pair, never a password and never
-- ACCOUNTADMIN. Replace <RSA_PUBLIC_KEY> before running.

USE ROLE ACCOUNTADMIN;


-- ------------------------------------------------------------
-- 1. Small warehouse that stops after 60 seconds, with a monthly limit
-- ------------------------------------------------------------
CREATE RESOURCE MONITOR IF NOT EXISTS food_delivery_monitor
    WITH CREDIT_QUOTA    = 10
         FREQUENCY       = MONTHLY
         START_TIMESTAMP = IMMEDIATELY
    TRIGGERS
        ON 80 PERCENT DO NOTIFY
        ON 100 PERCENT DO SUSPEND;

CREATE WAREHOUSE IF NOT EXISTS food_delivery_wh
    WAREHOUSE_SIZE      = XSMALL
    AUTO_SUSPEND        = 60
    AUTO_RESUME         = TRUE
    INITIALLY_SUSPENDED = TRUE
    RESOURCE_MONITOR    = food_delivery_monitor;


-- ------------------------------------------------------------
-- 2. Schemas
-- ------------------------------------------------------------
CREATE SCHEMA IF NOT EXISTS food_delivery.staging;
CREATE SCHEMA IF NOT EXISTS food_delivery.snapshots;
CREATE SCHEMA IF NOT EXISTS food_delivery.marts;
CREATE SCHEMA IF NOT EXISTS food_delivery.audit;


-- ------------------------------------------------------------
-- 3. Role with only what the pipeline needs
-- ------------------------------------------------------------
CREATE ROLE IF NOT EXISTS food_delivery_role;

GRANT USAGE ON WAREHOUSE food_delivery_wh TO ROLE food_delivery_role;
GRANT USAGE ON DATABASE food_delivery TO ROLE food_delivery_role;
GRANT USAGE ON SCHEMA food_delivery.raw TO ROLE food_delivery_role;
GRANT SELECT, INSERT ON ALL TABLES IN SCHEMA food_delivery.raw TO ROLE food_delivery_role;
GRANT USAGE ON STAGE food_delivery.raw.s3_stage TO ROLE food_delivery_role;
GRANT USAGE ON FILE FORMAT food_delivery.raw.csv_format TO ROLE food_delivery_role;

GRANT ALL ON SCHEMA food_delivery.staging TO ROLE food_delivery_role;
GRANT ALL ON SCHEMA food_delivery.snapshots TO ROLE food_delivery_role;
GRANT ALL ON SCHEMA food_delivery.marts TO ROLE food_delivery_role;
GRANT ALL ON SCHEMA food_delivery.audit TO ROLE food_delivery_role;

GRANT ROLE food_delivery_role TO ROLE sysadmin;


-- ------------------------------------------------------------
-- 4. Service user
-- ------------------------------------------------------------
CREATE USER IF NOT EXISTS food_delivery_svc
    TYPE              = SERVICE
    DEFAULT_ROLE      = food_delivery_role
    DEFAULT_WAREHOUSE = food_delivery_wh
    RSA_PUBLIC_KEY    = '<RSA_PUBLIC_KEY>';

GRANT ROLE food_delivery_role TO USER food_delivery_svc;

DESC USER food_delivery_svc;
