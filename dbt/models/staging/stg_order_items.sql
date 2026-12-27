-- One row per order line.
select
    order_id,
    try_to_number(line_number)           as line_number,
    menu_item_id,
    try_to_number(quantity)              as quantity,
    try_to_decimal(unit_price, 10, 2)    as unit_price,
    try_to_timestamp_ntz(ordered_at)     as ordered_at,
    _batch_id,
    _insert_ts
from {{ source('raw', 'order_items') }}
qualify row_number() over (
    partition by order_id, try_to_number(line_number)
    order by _insert_ts desc, _file_row_number desc
) = 1
