-- Current state: the latest daily file wins.
select
    customer_id,
    customer_name,
    city,
    address,
    try_to_timestamp_ntz(updated_at) as updated_at,
    _batch_id,
    _insert_ts
from {{ source('raw', 'customers') }}
qualify row_number() over (
    partition by customer_id
    order by _batch_id desc, _insert_ts desc, _file_row_number desc
) = 1
