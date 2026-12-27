-- ------------------------------------------------------------
-- Step 4b: load the daily master files (COPY INTO)
-- ------------------------------------------------------------
-- COPY remembers which files it loaded (64 days), so running it again
-- does not load the same file twice.
-- Order files are loaded by Snowpipe (03_snowpipe.sql).


-- ------------------------------------------------------------
-- 1. customers
-- ------------------------------------------------------------
COPY INTO food_delivery.raw.customers (
    customer_id,
    customer_name,
    city,
    address,
    updated_at,
    _file_name,
    _file_row_number,
    _file_last_modified,
    _batch_id
)
FROM (
    SELECT
        $1,
        $2,
        $3,
        $4,
        $5,
        METADATA$FILENAME,
        METADATA$FILE_ROW_NUMBER,
        METADATA$FILE_LAST_MODIFIED,
        REGEXP_SUBSTR(METADATA$FILENAME, '[0-9]{8}_[0-9]{6}')
    FROM @food_delivery.raw.s3_stage/incoming/customers/
)
FILE_FORMAT = (FORMAT_NAME = 'food_delivery.raw.csv_format')
PATTERN     = '.*[.]csv';


-- ------------------------------------------------------------
-- 2. restaurants
-- ------------------------------------------------------------
COPY INTO food_delivery.raw.restaurants (
    restaurant_id,
    restaurant_name,
    city,
    cuisine,
    rating,
    commission_pct,
    updated_at,
    _file_name,
    _file_row_number,
    _file_last_modified,
    _batch_id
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
        METADATA$FILENAME,
        METADATA$FILE_ROW_NUMBER,
        METADATA$FILE_LAST_MODIFIED,
        REGEXP_SUBSTR(METADATA$FILENAME, '[0-9]{8}_[0-9]{6}')
    FROM @food_delivery.raw.s3_stage/incoming/restaurants/
)
FILE_FORMAT = (FORMAT_NAME = 'food_delivery.raw.csv_format')
PATTERN     = '.*[.]csv';


-- ------------------------------------------------------------
-- 3. menu_items
-- ------------------------------------------------------------
COPY INTO food_delivery.raw.menu_items (
    menu_item_id,
    restaurant_id,
    item_name,
    price,
    updated_at,
    _file_name,
    _file_row_number,
    _file_last_modified,
    _batch_id
)
FROM (
    SELECT
        $1,
        $2,
        $3,
        $4,
        $5,
        METADATA$FILENAME,
        METADATA$FILE_ROW_NUMBER,
        METADATA$FILE_LAST_MODIFIED,
        REGEXP_SUBSTR(METADATA$FILENAME, '[0-9]{8}_[0-9]{6}')
    FROM @food_delivery.raw.s3_stage/incoming/menu_items/
)
FILE_FORMAT = (FORMAT_NAME = 'food_delivery.raw.csv_format')
PATTERN     = '.*[.]csv';


-- ------------------------------------------------------------
-- 4. riders
-- ------------------------------------------------------------
COPY INTO food_delivery.raw.riders (
    rider_id,
    rider_name,
    zone,
    updated_at,
    _file_name,
    _file_row_number,
    _file_last_modified,
    _batch_id
)
FROM (
    SELECT
        $1,
        $2,
        $3,
        $4,
        METADATA$FILENAME,
        METADATA$FILE_ROW_NUMBER,
        METADATA$FILE_LAST_MODIFIED,
        REGEXP_SUBSTR(METADATA$FILENAME, '[0-9]{8}_[0-9]{6}')
    FROM @food_delivery.raw.s3_stage/incoming/riders/
)
FILE_FORMAT = (FORMAT_NAME = 'food_delivery.raw.csv_format')
PATTERN     = '.*[.]csv';


-- ------------------------------------------------------------
-- 5. Check: rows per table
-- ------------------------------------------------------------
SELECT 'customers' AS table_name, COUNT(*) AS row_count FROM food_delivery.raw.customers
UNION ALL
SELECT 'restaurants' AS table_name, COUNT(*) AS row_count FROM food_delivery.raw.restaurants
UNION ALL
SELECT 'menu_items' AS table_name, COUNT(*) AS row_count FROM food_delivery.raw.menu_items
UNION ALL
SELECT 'riders' AS table_name, COUNT(*) AS row_count FROM food_delivery.raw.riders;
