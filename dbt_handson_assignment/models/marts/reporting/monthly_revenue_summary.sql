with base_orders as (
    select
        extract(year from order_date) as order_year,
        extract(month from order_date) as order_month,
        category,
        net_amount,
        gross_amount,
        quantity,
        order_id,
        customer_id
    from {{ ref('fct_orders') }}
    where payment_status = 'success'
),

category_revenue as (
    select
        order_year,
        order_month,
        category,
        sum(net_amount) as category_net_amount
    from base_orders
    group by 1, 2, 3
),

top_category_calc as (
    select distinct
        order_year,
        order_month,
        first_value(category) over (
            partition by order_year, order_month
            order by category_net_amount desc
        ) as top_category
    from category_revenue
),

monthly_totals as (
    select
        order_year,
        order_month,
        count(distinct order_id) as total_orders,
        sum(gross_amount) as total_gross_revenue,
        sum(net_amount) as total_net_revenue,
        sum(quantity) as total_quantity_sold,
        count(distinct customer_id) as unique_customers
    from base_orders
    group by 1, 2
)

select
    m.order_year,
    m.order_month,
    m.total_orders,
    m.total_gross_revenue,
    m.total_net_revenue,
    {{ dbt_utils.safe_divide('m.total_net_revenue', 'm.total_orders') }} as avg_order_value,
    m.total_quantity_sold,
    m.unique_customers,
    t.top_category
from monthly_totals m
join top_category_calc t
    on m.order_year = t.order_year
    and m.order_month = t.order_month