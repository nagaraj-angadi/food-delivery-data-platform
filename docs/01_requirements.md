# Requirements

A personal project on synthetic data. These are the requirements it was built to meet.

## Business questions

| Question | Answered from |
|---|---|
| How many orders and how much value per day? | `fact_orders`, `dim_date` |
| How long do deliveries take? | `fact_orders.delivery_minutes` |
| What does each restaurant sell, and at what commission? | `fact_orders`, `dim_restaurant` |
| Which dishes sell the most? | `fact_order_items`, `dim_menu_item` |

## Functional requirements

- Load order files every 2 hours and master files once a day.
- Keep history for address, rating, commission, price and rider zone.
- Update an order when a late status event arrives.
- Keep bad orders (negative amount, unknown restaurant) out of the facts and record why.

## Non-functional requirements

| Need | How it is met |
|---|---|
| Safe to rerun | Loaded files are skipped; models merge on their keys |
| Traceable | Audit columns on every table and a run log per file |
| No silent loss | Row counts checked; files that did not load go to `error/` |
| Secure | No keys in Git; key-pair login; least-privilege IAM and Snowflake role |
| Low cost | XSMALL warehouse, 60 second auto-suspend, credit limit |

## Out of scope

Real-time streaming, a separate production environment, infrastructure as code and dashboards.
