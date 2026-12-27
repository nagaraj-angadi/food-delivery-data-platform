-- ------------------------------------------------------------
-- Step 4b: load the daily master files (COPY INTO)
-- ------------------------------------------------------------
-- COPY remembers which files it has loaded, so running this again
-- does not load the same file twice.
-- Order files are loaded by Snowpipe instead (03_snowpipe.sql).

USE SCHEMA food_delivery.raw;


-- ------------------------------------------------------------
-- 1. See the files in S3
-- ------------------------------------------------------------
LIST @s3_stage;


-- ------------------------------------------------------------
-- 2. customers
-- ------------------------------------------------------------
COPY INTO customers (
    customer_id,
    customer_name,
    city,
    address,
    updated_at,
    _file_name
)
FROM (
    SELECT
        $1,
        $2,
        $3,
        $4,
        $5,
        METADATA$FILENAME
    FROM @s3_stage/customers/
)
FILE_FORMAT = (FORMAT_NAME = 'csv_format')
PATTERN     = '.*[.]csv';


-- ------------------------------------------------------------
-- 3. restaurants
-- ------------------------------------------------------------
COPY INTO restaurants (
    restaurant_id,
    restaurant_name,
    city,
    cuisine,
    rating,
    commission_pct,
    updated_at,
    _file_name
)
FROM (
    SELECT
        $1,
        $2,
        $3,
        $4,
        $5,
        $6,
        $7,
        METADATA$FILENAME
    FROM @s3_stage/restaurants/
)
FILE_FORMAT = (FORMAT_NAME = 'csv_format')
PATTERN     = '.*[.]csv';


-- ------------------------------------------------------------
-- 4. menu_items
-- ------------------------------------------------------------
COPY INTO menu_items (
    menu_item_id,
    restaurant_id,
    item_name,
    price,
    updated_at,
    _file_name
)
FROM (
    SELECT
        $1,
        $2,
        $3,
        $4,
        $5,
        METADATA$FILENAME
    FROM @s3_stage/menu_items/
)
FILE_FORMAT = (FORMAT_NAME = 'csv_format')
PATTERN     = '.*[.]csv';


-- ------------------------------------------------------------
-- 5. riders
-- ------------------------------------------------------------
COPY INTO riders (
    rider_id,
    rider_name,
    zone,
    updated_at,
    _file_name
)
FROM (
    SELECT
        $1,
        $2,
        $3,
        $4,
        METADATA$FILENAME
    FROM @s3_stage/riders/
)
FILE_FORMAT = (FORMAT_NAME = 'csv_format')
PATTERN     = '.*[.]csv';


-- ------------------------------------------------------------
-- 6. Check: rows per table
-- ------------------------------------------------------------
SELECT 'customers' AS table_name, COUNT(*) AS row_count FROM customers
UNION ALL
SELECT 'restaurants' AS table_name, COUNT(*) AS row_count FROM restaurants
UNION ALL
SELECT 'menu_items' AS table_name, COUNT(*) AS row_count FROM menu_items
UNION ALL
SELECT 'riders' AS table_name, COUNT(*) AS row_count FROM riders;
