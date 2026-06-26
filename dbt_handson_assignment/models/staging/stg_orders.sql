{{
  config(
    database = 'streamcar',
    schema = 'ANALYTICS_STREAMCART',
    materialized = 'incremental',
    unique_key = ['event_id', 'product_id'],
    incremental_strategy = 'merge',
    on_schema_change = 'sync_all_columns'
    )
}}
WITH import_orders AS (
    SELECT 
        {{ dbt_utils.star(from=source('raw_streamcart', 'raw_orders'), except=['_loaded_at', '_source']) }},
        _loaded_at
    FROM {{ source('raw_streamcart', 'raw_orders') }}
    WHERE 1=1
    {% if var('lookback_days', none) %}
    AND _loaded_at >= DATEADD('day', -{{ var('lookback_days') }}, CURRENT_TIMESTAMP())
    {% endif %}
    {% if is_incremental() %}
    AND _loaded_at > (SELECT MAX(_loaded_at) FROM {{ this }})
    {% endif %}
),

filtered_orders AS (
    SELECT
        data,
        _loaded_at,
        ROW_NUMBER() OVER (
            PARTITION BY TRIM(data:event_id)
            ORDER BY _loaded_at DESC
        ) AS rn
    FROM import_orders
    WHERE LOWER(TRIM(data:metadata.is_test_event)) != 'true'
    QUALIFY rn = 1
),

flattened_orders AS (
    SELECT
        data,
        _loaded_at,
        f.value AS item
    FROM filtered_orders,
        LATERAL FLATTEN(input => data:order.items) f
),

cleaned_orders AS (
    SELECT
        TRIM(data:event_id) AS event_id,
        _loaded_at,
        LOWER(REPLACE(TRIM(data:event_type), ' ', '_')) AS event_type,
        TO_TIMESTAMP(
            TRIM(data:occurred_at, '"'),
            'DD/MM/YYYY HH24:MI:SS'
        ) AS occurred_at,
        TRIM(data:customer.id) AS customer_id,
        {% if target.name == 'prod' %}
        INITCAP(TRIM(data:customer.name)) AS customer_name,
        LOWER(TRIM(data:customer.email)) AS customer_email,
        {% else %}
        'Customer_' || TRIM(data:customer.id) AS customer_name,
        MD5(LOWER(TRIM(data:customer.email))) AS customer_email,
        {% endif %}
        RIGHT(REGEXP_REPLACE(data:customer.phone::STRING, '[^0-9]', ''), 10) AS customer_phone,
        COALESCE(INITCAP(TRIM(data:customer.tier)), 'standard') AS customer_tier,
        INITCAP(TRIM(data:customer:address.city)) AS customer_city,
        UPPER(TRIM(data:customer:address.country)) AS country_code,
        TRIM(data:order:order_id) AS order_id,
        LOWER(REPLACE(data:order.channel, ' ', '_')) AS channel,
        {{ parse_date_flexible("data:order.placed_at::string", "DD/MM/YYYY", "YYYY-MM-DD") }} AS order_date,
        UPPER(TRIM(data:order.currency)) AS currency_code,
        {{ clean_amount("data:order.total_amount::string") }} AS order_total,
        TRIM(item:product_id) AS product_id,
        COALESCE(NULLIF(item:qty::INTEGER, 0), 1) AS quantity,
        {{ clean_amount("item:unit_price::string") }} AS unit_price,
        CASE
            WHEN item:discount_pct::FLOAT > 60 THEN NULL
            ELSE item:discount_pct::FLOAT
        END AS discount_pct,
        LOWER(REPLACE(TRIM(data:order.payment.method), ' ', '_')) AS payment_method,
        LOWER(TRIM(data:order.payment.status)) AS payment_status,
        COALESCE(NULLIF(item:qty::INTEGER, 0), 1)
            * {{ clean_amount("item:unit_price::string") }}
            AS gross_amount,
        COALESCE(NULLIF(item:qty::INTEGER, 0), 1)
            * {{ clean_amount("item:unit_price::string") }}
            * (1 - COALESCE(
                CASE WHEN item:discount_pct::FLOAT > 60 THEN NULL
                     ELSE item:discount_pct::FLOAT END,
                0) / 100)
            AS net_amount
    FROM flattened_orders
)

SELECT *
FROM cleaned_orders