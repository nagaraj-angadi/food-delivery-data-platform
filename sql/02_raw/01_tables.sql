-- Step 4a: raw tables. Everything is text so a bad value never stops a load;
-- types and checks come later in dbt staging.
USE SCHEMA food_delivery.raw;

-- How to read the CSV files
CREATE FILE FORMAT IF NOT EXISTS csv_format
  TYPE = CSV
  SKIP_HEADER = 1
  FIELD_OPTIONALLY_ENCLOSED_BY = '"'
  EMPTY_FIELD_AS_NULL = TRUE;

-- Files that arrive every few minutes
CREATE TABLE IF NOT EXISTS orders (
  order_id STRING, customer_id STRING, restaurant_id STRING, rider_id STRING,
  status STRING, event_ts STRING, order_amount STRING, delivery_fee STRING,
  _file_name STRING, _loaded_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP());

CREATE TABLE IF NOT EXISTS order_items (
  order_id STRING, line_number STRING, menu_item_id STRING, quantity STRING,
  unit_price STRING, ordered_at STRING,
  _file_name STRING, _loaded_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP());

-- Daily master files
CREATE TABLE IF NOT EXISTS customers (
  customer_id STRING, customer_name STRING, city STRING, address STRING, updated_at STRING,
  _file_name STRING, _loaded_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP());

CREATE TABLE IF NOT EXISTS restaurants (
  restaurant_id STRING, restaurant_name STRING, city STRING, cuisine STRING,
  rating STRING, commission_pct STRING, updated_at STRING,
  _file_name STRING, _loaded_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP());

CREATE TABLE IF NOT EXISTS menu_items (
  menu_item_id STRING, restaurant_id STRING, item_name STRING, price STRING, updated_at STRING,
  _file_name STRING, _loaded_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP());

CREATE TABLE IF NOT EXISTS riders (
  rider_id STRING, rider_name STRING, zone STRING, updated_at STRING,
  _file_name STRING, _loaded_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP());

-- Check: six tables
SHOW TABLES IN SCHEMA food_delivery.raw;
