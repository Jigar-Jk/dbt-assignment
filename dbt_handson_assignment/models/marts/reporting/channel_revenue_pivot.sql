select
    customer_id,
    {{ dbt_utils.pivot(
        column='channel',
        values=['mobile_app', 'web', 'partner_api'],
        then_value='net_amount',
        else_value=0,
        agg='sum',
        suffix='_revenue'
    ) }}
from {{ ref('fct_orders') }}
group by customer_id
