with orders as (
    select * from {{ ref('int_orders_enriched') }}
),

customer_metrics as (
    select
        customer_id,
        customer_name,
        customer_email as email,
        customer_phone as phone,
        customer_tier,
        customer_city as city,
        country_code,
        count(distinct case when payment_status = 'success' then order_id end) as total_orders,
        coalesce(sum(case when payment_status = 'success' then gross_amount end), 0) as total_gross_revenue,
        coalesce(sum(case when payment_status = 'success' then net_amount end), 0) as total_net_revenue,
        datediff('day', max(order_date), current_date) as days_since_last_order
    from orders
    group by 
        customer_id,
        customer_name,
        customer_email,
        customer_phone,
        customer_tier,
        customer_city,
        country_code
),

segmented_customers as (
    select
        customer_id,
        customer_name,
        email,
        phone,
        customer_tier,
        city,
        country_code,
        total_orders,
        total_gross_revenue,
        total_net_revenue,
        coalesce({{ dbt_utils.safe_divide('total_net_revenue', 'total_orders') }}, 0) as avg_order_value,
        days_since_last_order,
        case 
            when total_orders >= 10 then 'Platinum'
            when total_orders >= 5 then 'Gold'
            when total_orders >= 2 then 'Silver'
            else 'Bronze'
        end as customer_segment
    from customer_metrics
)

select * from segmented_customers

