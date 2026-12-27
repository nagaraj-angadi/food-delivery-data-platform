-- ------------------------------------------------------------
-- Check: did every file load?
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
