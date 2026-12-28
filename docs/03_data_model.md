# Data model

Star schema in `FOOD_DELIVERY.MARTS`.

```mermaid
erDiagram
    DIM_CUSTOMER   ||--o{ FACT_ORDERS      : customer_sk
    DIM_RESTAURANT ||--o{ FACT_ORDERS      : restaurant_sk
    DIM_RIDER      |o--o{ FACT_ORDERS      : rider_sk
    DIM_DATE       ||--o{ FACT_ORDERS      : date_key
    DIM_DATE       ||--o{ FACT_ORDER_ITEMS : date_key
    DIM_MENU_ITEM  ||--o{ FACT_ORDER_ITEMS : menu_item_sk

    FACT_ORDERS {
        string order_id PK
        number date_key FK
        string customer_sk FK
        string restaurant_sk FK
        string rider_sk FK
        string order_status
        number order_amount
        number delivery_minutes
    }
    FACT_ORDER_ITEMS {
        string order_id PK
        number line_number PK
        number date_key FK
        string menu_item_sk FK
        number quantity
        number line_amount
    }
```

| Table | One row is | History |
|---|---|---|
| `fact_orders` | one order | updated as status changes |
| `fact_order_items` | one dish line in an order | updated if the line changes |
| `dim_customer` | one version of a customer | Type 2: address |
| `dim_restaurant` | one version of a restaurant | Type 2: rating, commission |
| `dim_menu_item` | one version of a menu item | Type 2: price |
| `dim_rider` | one version of a rider | Type 2: zone |
| `dim_date` | one calendar day | none |
