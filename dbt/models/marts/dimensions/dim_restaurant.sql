-- Type 1 columns come from the current row, Type 2 columns from each version.
with versions as (
    select
        *,
        row_number() over (partition by restaurant_id order by dbt_valid_from) as scd_version,
        lead(_insert_ts) over (partition by restaurant_id order by dbt_valid_from) as closed_ts
    from {{ ref('snp_restaurants') }}
)

select
    md5(v.restaurant_id || '|' || v.scd_version)    as restaurant_sk,
    v.restaurant_id,
    l.restaurant_name,
    l.city,
    l.cuisine,
    v.rating,
    v.commission_pct,
    -- the first version covers everything before it
    iff(v.scd_version = 1, to_timestamp_ntz('1900-01-01'), v.dbt_valid_from) as valid_from,
    v.dbt_valid_to                        as valid_to,
    iff(v.dbt_valid_to = to_timestamp_ntz('9999-12-31'), 1, 0) as curr_ind,
    v.scd_version,
    v._batch_id,
    v._insert_ts,
    coalesce(v.closed_ts, v._insert_ts)   as _update_ts
from versions v
join {{ ref('stg_restaurants') }} l
    on l.restaurant_id = v.restaurant_id
