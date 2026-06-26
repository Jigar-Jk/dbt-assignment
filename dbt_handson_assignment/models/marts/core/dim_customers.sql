with customer_summary as (
    select * from {{ ref('int_customer_summary') }}
),

country_config as (
    select * from {{ ref('country_config') }}
)

select
    c.customer_id,
    c.customer_name,
    c.email,
    c.phone,
    c.customer_tier,
    c.city,
    c.country_code,
    co.country_name,
    co.region,
    co.currency_default,
    c.total_orders,
    c.total_gross_revenue,
    c.total_net_revenue,
    {{ dbt_utils.safe_divide('c.total_net_revenue', 'c.total_orders') }} as avg_order_value,
    c.days_since_last_order,
    c.customer_segment
from customer_summary c
left join country_config co
    on c.country_code = co.country_code
