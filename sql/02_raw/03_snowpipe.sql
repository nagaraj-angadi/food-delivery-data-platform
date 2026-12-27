-- ------------------------------------------------------------
-- Step 4c: Snowpipe loads order files as soon as they land
-- ------------------------------------------------------------
-- S3 sends a message for each new file under incoming/ to the queue
-- shown in notification_channel, and the pipe loads that file.
-- A file that cannot be read is skipped (the default for pipes).


-- ------------------------------------------------------------
-- 1. orders
-- ------------------------------------------------------------
CREATE PIPE IF NOT EXISTS food_delivery.raw.orders_pipe
    AUTO_INGEST = TRUE
AS
    COPY INTO food_delivery.raw.orders (
        order_id,
        customer_id,
        restaurant_id,
        rider_id,
        status,
        event_ts,
        order_amount,
        delivery_fee,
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
            $8,
            METADATA$FILENAME,
            METADATA$FILE_ROW_NUMBER,
            METADATA$FILE_LAST_MODIFIED,
            REGEXP_SUBSTR(METADATA$FILENAME, '[0-9]{8}_[0-9]{6}')
        FROM @food_delivery.raw.s3_stage/incoming/orders/
    )
    FILE_FORMAT = (FORMAT_NAME = 'food_delivery.raw.csv_format')
    PATTERN     = '.*[.]csv';


-- ------------------------------------------------------------
-- 2. order_items
-- ------------------------------------------------------------
CREATE PIPE IF NOT EXISTS food_delivery.raw.order_items_pipe
    AUTO_INGEST = TRUE
AS
    COPY INTO food_delivery.raw.order_items (
        order_id,
        line_number,
        menu_item_id,
        quantity,
        unit_price,
        ordered_at,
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
            METADATA$FILENAME,
            METADATA$FILE_ROW_NUMBER,
            METADATA$FILE_LAST_MODIFIED,
            REGEXP_SUBSTR(METADATA$FILENAME, '[0-9]{8}_[0-9]{6}')
        FROM @food_delivery.raw.s3_stage/incoming/order_items/
    )
    FILE_FORMAT = (FORMAT_NAME = 'food_delivery.raw.csv_format')
    PATTERN     = '.*[.]csv';


-- ------------------------------------------------------------
-- 3. Queue address for the S3 event notification
-- ------------------------------------------------------------
SHOW PIPES IN SCHEMA food_delivery.raw;
