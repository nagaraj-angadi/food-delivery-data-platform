-- Current state: the latest daily file wins.
select
    menu_item_id,
    restaurant_id,
    item_name,
    try_to_decimal(price, 10, 2) as price,
    try_to_timestamp_ntz(updated_at) as updated_at,
    _batch_id,
    _insert_ts
from {{ source('raw', 'menu_items') }}
qualify row_number() over (
    partition by menu_item_id
    order by _batch_id desc, _insert_ts desc, _file_row_number desc
) = 1
