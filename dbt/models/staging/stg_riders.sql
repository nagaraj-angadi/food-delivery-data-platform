-- Current state: the latest daily file wins.
select
    rider_id,
    rider_name,
    zone,
    try_to_timestamp_ntz(updated_at) as updated_at,
    _batch_id,
    _insert_ts
from {{ source('raw', 'riders') }}
qualify row_number() over (
    partition by rider_id
    order by _batch_id desc, _insert_ts desc, _file_row_number desc
) = 1
