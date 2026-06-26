with product_sales as (
    select
        product_id,
        product_name,
        category,
        count(distinct order_id) as total_orders,
        sum(quantity) as total_quantity_sold,
        sum(net_amount) as total_net_revenue
    from {{ ref('fct_orders') }}
    group by 1, 2, 3
),

product_inventory as (
    select
        product_id,
        qty_on_hand,
        reorder_level
    from {{ ref('stg_products') }}
)

select
    s.product_id,
    s.product_name,
    s.category,
    s.total_orders,
    s.total_quantity_sold,
    s.total_net_revenue,
    i.qty_on_hand,
    i.reorder_level,
    rank() over (
        partition by s.category 
        order by s.total_net_revenue desc
    ) as revenue_rank
from product_sales s
left join product_inventory i
    on s.product_id = i.product_id
