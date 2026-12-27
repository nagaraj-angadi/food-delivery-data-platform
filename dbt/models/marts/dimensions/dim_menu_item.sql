-- Type 1 columns come from the current row, Type 2 columns from each version.
with versions as (
    select
        *,
        row_number() over (partition by menu_item_id order by dbt_valid_from) as scd_version,
        lead(_insert_ts) over (partition by menu_item_id order by dbt_valid_from) as closed_ts
    from {{ ref('snp_menu_items') }}
)

select
    md5(v.menu_item_id || '|' || v.scd_version)    as menu_item_sk,
    v.menu_item_id,
    l.restaurant_id,
    l.item_name,
    v.price,
    -- the first version covers everything before it
    iff(v.scd_version = 1, to_timestamp_ntz('1900-01-01'), v.dbt_valid_from) as valid_from,
    v.dbt_valid_to                        as valid_to,
    iff(v.dbt_valid_to = to_timestamp_ntz('9999-12-31'), 1, 0) as curr_ind,
    v.scd_version,
    v._batch_id,
    v._insert_ts,
    coalesce(v.closed_ts, v._insert_ts)   as _update_ts
from versions v
join {{ ref('stg_menu_items') }} l
    on l.menu_item_id = v.menu_item_id
