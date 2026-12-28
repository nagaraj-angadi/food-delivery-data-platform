-- ------------------------------------------------------------
-- Check: files and rows loaded per table
-- ------------------------------------------------------------
SELECT
    table_name,
    COUNT(DISTINCT _file_name) AS files,
    COUNT(*)                   AS row_count
FROM (
    SELECT 'orders' AS table_name, _file_name FROM food_delivery.raw.orders
    UNION ALL
    SELECT 'order_items' AS table_name, _file_name FROM food_delivery.raw.order_items
    UNION ALL
    SELECT 'customers' AS table_name, _file_name FROM food_delivery.raw.customers
    UNION ALL
    SELECT 'restaurants' AS table_name, _file_name FROM food_delivery.raw.restaurants
    UNION ALL
    SELECT 'menu_items' AS table_name, _file_name FROM food_delivery.raw.menu_items
    UNION ALL
    SELECT 'riders' AS table_name, _file_name FROM food_delivery.raw.riders
)
GROUP BY table_name
ORDER BY table_name;


-- ------------------------------------------------------------
-- Why did Snowpipe reject a file? (last 2 hours)
-- ------------------------------------------------------------
SELECT
    file_name,
    status,
    row_count,
    first_error_message,
    last_load_time
FROM TABLE(food_delivery.information_schema.copy_history(
    TABLE_NAME => 'food_delivery.raw.orders',
    START_TIME => DATEADD(hour, -2, CURRENT_TIMESTAMP())
))
WHERE status <> 'Loaded'
ORDER BY last_load_time DESC;
