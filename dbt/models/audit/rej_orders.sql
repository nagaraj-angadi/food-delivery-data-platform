-- Orders that must not reach the facts, with the reason.
with orders as (
    select
        order_id,
        max(restaurant_id)    as restaurant_id,
        min(order_amount)     as order_amount,
        max(_batch_id)        as _batch_id
    from {{ ref('stg_order_events') }}
    group by order_id
)

select
    o.order_id,
    o.restaurant_id,
    o.order_amount,
    case
        when o.order_amount is null or o.order_amount < 0 then 'bad_amount'
        else 'unknown_restaurant'
    end                   as reject_reason,
    o._batch_id,
    sysdate()             as _insert_ts
from orders o
left join {{ ref('stg_restaurants') }} r
    on r.restaurant_id = o.restaurant_id
where o.order_amount is null
   or o.order_amount < 0
   or r.restaurant_id is null
