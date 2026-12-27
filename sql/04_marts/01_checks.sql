-- ------------------------------------------------------------
-- 1. Late events: these day 1 orders got "delivered" on day 2
-- ------------------------------------------------------------
SELECT
    order_id,
    order_status,
    delivered_at,
    delivery_minutes,
    _insert_ts,
    _update_ts
FROM food_delivery.marts.fact_orders
WHERE order_id IN ('O2026120100050', 'O2026120100082', 'O2026120100342')
ORDER BY order_id;


-- ------------------------------------------------------------
-- 2. Orders per day: inserted and later updated
-- ------------------------------------------------------------
SELECT
    date_key,
    COUNT(*)                            AS orders,
    COUNT_IF(_update_ts > _insert_ts)   AS updated_later
FROM food_delivery.marts.fact_orders
GROUP BY date_key
ORDER BY date_key;


-- ------------------------------------------------------------
-- 3. SCD2: history of two customers who moved
-- ------------------------------------------------------------
SELECT
    customer_id,
    address,
    valid_from,
    valid_to,
    curr_ind,
    scd_version
FROM food_delivery.marts.dim_customer
WHERE customer_id IN (
    SELECT customer_id
    FROM food_delivery.marts.dim_customer
    WHERE scd_version = 2
    ORDER BY customer_id
    LIMIT 2
)
ORDER BY customer_id, scd_version;
