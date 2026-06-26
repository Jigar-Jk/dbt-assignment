with base_metrics as (
    select
        order_date,
        channel,
        count(distinct order_id) as total_orders,
        count(distinct case when payment_status = 'success' then order_id end) as total_successful_orders,
        coalesce(sum(case when payment_status = 'success' then gross_amount end), 0) as total_gross_revenue,
        coalesce(sum(case when payment_status = 'success' then net_amount end), 0) as total_net_revenue
    from {{ ref('fct_orders') }}
    group by 1, 2
),

payment_method_counts as (
    select
        order_date,
        channel,
        payment_method,
        count(distinct order_id) as order_count,
        rank() over (
            partition by order_date, channel 
            order by count(distinct order_id) desc, payment_method asc
        ) as payment_rank
    from {{ ref('fct_orders') }}
    where payment_method is not null
    group by 1, 2, 3
),

top_payment_method as (
    select
        order_date,
        channel,
        payment_method as most_used_payment_method
    from payment_method_counts
    where payment_rank = 1
)

select
    m.order_date,
    m.channel,
    m.total_orders,
    m.total_gross_revenue,
    m.total_net_revenue,
    coalesce({{ dbt_utils.safe_divide('m.total_net_revenue', 'm.total_successful_orders') }}, 0.0) as avg_order_value,
    coalesce({{ dbt_utils.safe_divide('m.total_successful_orders', 'm.total_orders') }} * 100, 0.0) as success_rate_pct,
    p.most_used_payment_method
from base_metrics m
left join top_payment_method p
    on m.order_date = p.order_date
    and m.channel = p.channel
