-- One row per order line, with the price version that applied at order time.
{{ config(
    unique_key=['order_id', 'line_number'],
    incremental_strategy='merge',
    merge_exclude_columns=['_insert_ts']
) }}

with lines as (
    select *
    from {{ ref('stg_order_items') }}
    where order_id not in (select order_id from {{ ref('rej_orders') }})
    {% if is_incremental() %}
      and _insert_ts >= (
          select dateadd(day, -3, coalesce(max(_src_insert_ts), '1900-01-01'::timestamp_ntz))
          from {{ this }}
      )
    {% endif %}
),

keyed as (
    select
        l.order_id,
        l.line_number,
        to_number(to_char(l.ordered_at, 'YYYYMMDD'))    as date_key,
        m.menu_item_sk,
        l.quantity,
        l.unit_price,
        l.quantity * l.unit_price                       as line_amount,
        l.ordered_at,
        l._batch_id,
        l._insert_ts                                    as _src_insert_ts,
        md5(concat_ws('|',
            coalesce(m.menu_item_sk, '-'),
            coalesce(l.quantity::string, '-'),
            coalesce(l.unit_price::string, '-'),
            coalesce(l.ordered_at::string, '-')))       as _row_hash
    from lines l
    left join {{ ref('dim_menu_item') }} m
        on m.menu_item_id = l.menu_item_id
       and l.ordered_at >= m.valid_from and l.ordered_at < m.valid_to
)

select
    k.*,
    sysdate()    as _insert_ts,
    sysdate()    as _update_ts
from keyed k
{% if is_incremental() %}
left join {{ this }} t
    on t.order_id = k.order_id and t.line_number = k.line_number
where t.order_id is null
   or t._row_hash <> k._row_hash
{% endif %}
