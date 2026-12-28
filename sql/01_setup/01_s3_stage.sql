-- ------------------------------------------------------------
-- Connect Snowflake to the S3 bucket (no AWS key stored)
-- ------------------------------------------------------------
-- Replace <AWS_ACCOUNT_ID> and <BUCKET_NAME> before running.
-- Run as ACCOUNTADMIN.


-- ------------------------------------------------------------
-- 1. Storage integration
-- ------------------------------------------------------------
CREATE STORAGE INTEGRATION IF NOT EXISTS food_delivery_s3_int
    TYPE                      = EXTERNAL_STAGE
    STORAGE_PROVIDER          = 'S3'
    ENABLED                   = TRUE
    STORAGE_AWS_ROLE_ARN      = 'arn:aws:iam::<AWS_ACCOUNT_ID>:role/food-delivery-snowflake-role'
    STORAGE_ALLOWED_LOCATIONS = ('s3://<BUCKET_NAME>/');

-- Copy STORAGE_AWS_IAM_USER_ARN and STORAGE_AWS_EXTERNAL_ID from this output
-- into the role's trust policy (aws/snowflake_trust_policy.json).
DESC INTEGRATION food_delivery_s3_int;


-- ------------------------------------------------------------
-- 2. Database and schema
-- ------------------------------------------------------------
CREATE DATABASE IF NOT EXISTS food_delivery;

CREATE SCHEMA IF NOT EXISTS food_delivery.raw;


-- ------------------------------------------------------------
-- 3. Stage: a named pointer to the bucket
-- ------------------------------------------------------------
CREATE STAGE IF NOT EXISTS food_delivery.raw.s3_stage
    URL                 = 's3://<BUCKET_NAME>/'
    STORAGE_INTEGRATION = food_delivery_s3_int;

-- Passes when this runs without an access error.
LIST @food_delivery.raw.s3_stage;
