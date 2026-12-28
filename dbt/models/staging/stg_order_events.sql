-- One row per order and status. Converts text to proper types and removes duplicates.
select
    order_id,
    customer_id,
    restaurant_id,
    rider_id,
    lower(status)                          as status,
    try_to_timestamp_ntz(event_ts)         as event_ts,
    try_to_decimal(order_amount, 10, 2)    as order_amount,
    try_to_decimal(delivery_fee, 10, 2)    as delivery_fee,
    _batch_id,
    _insert_ts
from {{ source('raw', 'orders') }}
qualify row_number() over (
    partition by order_id, lower(status)
    order by _insert_ts desc, _file_row_number desc
) = 1
