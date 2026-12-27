-- Current state: the latest daily file wins.
select
    restaurant_id,
    restaurant_name,
    city,
    cuisine,
    try_to_decimal(rating, 3, 1) as rating,
    try_to_decimal(commission_pct, 5, 2) as commission_pct,
    try_to_timestamp_ntz(updated_at) as updated_at,
    _batch_id,
    _insert_ts
from {{ source('raw', 'restaurants') }}
qualify row_number() over (
    partition by restaurant_id
    order by _batch_id desc, _insert_ts desc, _file_row_number desc
) = 1
