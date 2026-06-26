{{
  config(
    materialized='incremental',
    unique_key='order_line_key',
    incremental_strategy='merge',
    on_schema_change='sync_all_columns',
    cluster_by=['order_date'],
    post_hook=[
      """
      execute immediate $$
      begin
        begin
          execute immediate 'alter table {{ this }} recluster';
        exception
          when other then
            null;
        end;
      end;
      $$
      """,
      "{% if target.name == 'prod' %} grant select on {{ this }} to role prod_reader {% endif %}"
    ]
  )
}}

with orders_enriched as (
    select 
        *
    from {{ ref('int_orders_enriched') }}
    {% if is_incremental() %}
    where order_date > (select max(order_date) from {{ this }})
    {% endif %}
),

fact_orders as (
    select
        o.event_id,
        o.order_id,
        o.customer_id,
        o.product_id,
        o.order_date,
        o.channel,
        c.channel_label,
        c.channel_group,
        o.currency_code,
        o.payment_method,
        o.payment_status,
        o.quantity,
        o.unit_price,
        o.discount_pct,
        o.gross_amount,
        o.net_amount,

        o.customer_name,
        o.customer_tier,
        o.customer_city as city,

        o.product_name,
        o.category,
        o.sub_category,
        o.brand,
        o.margin_pct,
        o.is_low_stock,

        {{ dbt_utils.generate_surrogate_key(['o.order_id', 'o.product_id']) }} as order_line_key

        {% if var('show_margin', false) %}
        , o.margin_pct * (1 - coalesce(o.discount_pct, 0) / 100) as effective_margin_pct
        {% endif %}

    from orders_enriched o
    left join {{ ref('channel_mapping') }} c
        on o.channel = c.channel_code
)

select * from fact_orders