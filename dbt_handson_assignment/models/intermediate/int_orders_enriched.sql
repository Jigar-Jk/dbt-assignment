with orders as (
    select 
        *
    from {{ ref('stg_orders') }}
),
products as (
    select 
        *
    from {{ ref('stg_products') }}
),
filtered_orders as (
    select 
        o.*,
        p.product_name,
        p.category,
        p.sub_category,
        p.brand,
        p.margin_pct,
        p.is_low_stock,
        case 
            when o.discount_pct > 0 then True
            else False
        end as is_discounted
    from orders o
         join products p
        on o.product_id = p.product_id
    where o.event_type = 'order_placed' or o.event_type = 'order placed'
)
select * from filtered_orders