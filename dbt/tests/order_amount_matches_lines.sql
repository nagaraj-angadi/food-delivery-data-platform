-- The order total must equal the sum of its lines.
select f.order_id, f.order_amount, sum(i.line_amount) as lines_total
from {{ ref('fact_orders') }} f
join {{ ref('fact_order_items') }} i
    on i.order_id = f.order_id
group by f.order_id, f.order_amount
having abs(f.order_amount - sum(i.line_amount)) > 0.01
