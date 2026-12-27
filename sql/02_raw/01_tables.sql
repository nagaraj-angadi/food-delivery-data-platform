-- ------------------------------------------------------------
-- Step 4a: raw tables
-- ------------------------------------------------------------
-- Every source column is text, so a bad value never stops a load.
-- Types and checks come later in dbt staging. Rows are only ever added.
--
-- Audit columns on every table:
--   _file_name           file the row came from
--   _file_row_number     line number inside that file
--   _file_last_modified  when the file reached S3 (UTC)
--   _batch_id            YYYYMMDD_HHMMSS taken from the file name
--   _insert_ts           when the row was loaded (UTC)

USE SCHEMA food_delivery.raw;


-- ------------------------------------------------------------
-- How to read the CSV files
-- ------------------------------------------------------------
CREATE FILE FORMAT IF NOT EXISTS csv_format
    TYPE                         = CSV
    SKIP_HEADER                  = 1
    FIELD_OPTIONALLY_ENCLOSED_BY = '"'
    EMPTY_FIELD_AS_NULL          = TRUE;


-- ------------------------------------------------------------
-- Files that arrive every few hours
-- ------------------------------------------------------------
-- One row per order status change
CREATE TABLE IF NOT EXISTS orders (
    order_id             STRING,
    customer_id          STRING,
    restaurant_id        STRING,
    rider_id             STRING,
    status               STRING,
    event_ts             STRING,
    order_amount         STRING,
    delivery_fee         STRING,
    _file_name           STRING,
    _file_row_number     NUMBER,
    _file_last_modified  TIMESTAMP_NTZ,
    _batch_id            STRING,
    _insert_ts           TIMESTAMP_NTZ DEFAULT SYSDATE()
);

-- One row per item in an order
CREATE TABLE IF NOT EXISTS order_items (
    order_id             STRING,
    line_number          STRING,
    menu_item_id         STRING,
    quantity             STRING,
    unit_price           STRING,
    ordered_at           STRING,
    _file_name           STRING,
    _file_row_number     NUMBER,
    _file_last_modified  TIMESTAMP_NTZ,
    _batch_id            STRING,
    _insert_ts           TIMESTAMP_NTZ DEFAULT SYSDATE()
);


-- ------------------------------------------------------------
-- Daily master files
-- ------------------------------------------------------------
-- Customers
CREATE TABLE IF NOT EXISTS customers (
    customer_id          STRING,
    customer_name        STRING,
    city                 STRING,
    address              STRING,
    updated_at           STRING,
    _file_name           STRING,
    _file_row_number     NUMBER,
    _file_last_modified  TIMESTAMP_NTZ,
    _batch_id            STRING,
    _insert_ts           TIMESTAMP_NTZ DEFAULT SYSDATE()
);

-- Restaurants
CREATE TABLE IF NOT EXISTS restaurants (
    restaurant_id        STRING,
    restaurant_name      STRING,
    city                 STRING,
    cuisine              STRING,
    rating               STRING,
    commission_pct       STRING,
    updated_at           STRING,
    _file_name           STRING,
    _file_row_number     NUMBER,
    _file_last_modified  TIMESTAMP_NTZ,
    _batch_id            STRING,
    _insert_ts           TIMESTAMP_NTZ DEFAULT SYSDATE()
);

-- Menu items and prices
CREATE TABLE IF NOT EXISTS menu_items (
    menu_item_id         STRING,
    restaurant_id        STRING,
    item_name            STRING,
    price                STRING,
    updated_at           STRING,
    _file_name           STRING,
    _file_row_number     NUMBER,
    _file_last_modified  TIMESTAMP_NTZ,
    _batch_id            STRING,
    _insert_ts           TIMESTAMP_NTZ DEFAULT SYSDATE()
);

-- Delivery riders
CREATE TABLE IF NOT EXISTS riders (
    rider_id             STRING,
    rider_name           STRING,
    zone                 STRING,
    updated_at           STRING,
    _file_name           STRING,
    _file_row_number     NUMBER,
    _file_last_modified  TIMESTAMP_NTZ,
    _batch_id            STRING,
    _insert_ts           TIMESTAMP_NTZ DEFAULT SYSDATE()
);


-- ------------------------------------------------------------
-- Check: six tables
-- ------------------------------------------------------------
SHOW TABLES IN SCHEMA food_delivery.raw;
