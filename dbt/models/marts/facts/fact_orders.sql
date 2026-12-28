-- One row per order. An order is rebuilt from all its events whenever a new
-- one arrives, so late events update the row. Unchanged rows are not touched.
{{ config(
    unique_key='order_id',
    incremental_strategy='merge',
    merge_exclude_columns=['_insert_ts']
) }}

with changed as (
    select distinct order_id
    from {{ ref('stg_order_events') }}
    {% if is_incremental() %}
    -- re-read rows loaded in the last 3 days, as a safety margin for late files
    where _insert_ts >= (
        select dateadd(day, -3, coalesce(max(_src_insert_ts), '1900-01-01'::timestamp_ntz))
        from {{ this }}
    )
    {% endif %}
),

orders as (
    select
        order_id,
        max(customer_id)                                  as customer_id,
        max(restaurant_id)                                as restaurant_id,
        max(rider_id)                                     as rider_id,
        min(iff(status = 'placed', event_ts, null))       as placed_at,
        min(iff(status = 'accepted', event_ts, null))     as accepted_at,
        min(iff(status = 'picked_up', event_ts, null))    as picked_up_at,
        min(iff(status = 'delivered', event_ts, null))    as delivered_at,
        min(iff(status = 'cancelled', event_ts, null))    as cancelled_at,
        max(order_amount)                                 as order_amount,
        max(delivery_fee)                                 as delivery_fee,
        max(_batch_id)                                    as _batch_id,
        max(_insert_ts)                                   as _src_insert_ts
    from {{ ref('stg_order_events') }}
    where order_id in (select order_id from changed)
      and order_id not in (select order_id from {{ ref('rej_orders') }})
    group by order_id
    -- wait for the "placed" event before the order appears
    having min(iff(status = 'placed', event_ts, null)) is not null
),

keyed as (
    select
        o.order_id,
        to_number(to_char(o.placed_at, 'YYYYMMDD'))      as date_key,
        c.customer_sk,
        r.restaurant_sk,
        d.rider_sk,
        case
            when o.delivered_at is not null then 'delivered'
            when o.cancelled_at is not null then 'cancelled'
            when o.picked_up_at is not null then 'picked_up'
            when o.accepted_at is not null then 'accepted'
            else 'placed'
        end                                              as order_status,
        o.placed_at,
        o.accepted_at,
        o.picked_up_at,
        o.delivered_at,
        o.cancelled_at,
        o.order_amount,
        o.delivery_fee,
        datediff(minute, o.placed_at, o.delivered_at)    as delivery_minutes,
        o._batch_id,
        o._src_insert_ts
    from orders o
    left join {{ ref('dim_customer') }} c
        on c.customer_id = o.customer_id
       and o.placed_at >= c.valid_from and o.placed_at < c.valid_to
    left join {{ ref('dim_restaurant') }} r
        on r.restaurant_id = o.restaurant_id
       and o.placed_at >= r.valid_from and o.placed_at < r.valid_to
    left join {{ ref('dim_rider') }} d
        on d.rider_id = o.rider_id
       and o.placed_at >= d.valid_from and o.placed_at < d.valid_to
),

hashed as (
    select
        *,
        md5(array_to_string(array_construct_compact(
            date_key, customer_sk, restaurant_sk, coalesce(rider_sk, '-'), order_status,
            coalesce(accepted_at::string, '-'), coalesce(picked_up_at::string, '-'),
            coalesce(delivered_at::string, '-'), coalesce(cancelled_at::string, '-'),
            order_amount, delivery_fee
        ), '|'))                                         as _row_hash
    from keyed
)

select
    h.*,
    sysdate()    as _insert_ts,
    sysdate()    as _update_ts
from hashed h
{% if is_incremental() %}
left join {{ this }} t
    on t.order_id = h.order_id
where t.order_id is null
   or t._row_hash <> h._row_hash
{% endif %}
