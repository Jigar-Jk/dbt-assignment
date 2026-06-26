{% snapshot customer_tier_snapshot %}

{{
    config(
      target_database=target.database,
      target_schema='snapshots',
      unique_key='customer_id',
      strategy='timestamp',
      updated_at='_loaded_at',
    )
}}

WITH customer_states AS (
    SELECT
        TRIM(data:customer.id::STRING) AS customer_id,
        COALESCE(INITCAP(TRIM(data:customer.tier::STRING)), 'Standard') AS customer_tier,
        INITCAP(TRIM(data:customer:address.city::STRING)) AS city,
        _loaded_at,
        ROW_NUMBER() OVER (
            PARTITION BY TRIM(data:customer.id::STRING)
            ORDER BY _loaded_at DESC
        ) AS rn
    FROM {{ source('raw_streamcart', 'raw_orders') }}
    WHERE TRIM(data:customer.id::STRING) IS NOT NULL
)

SELECT
    customer_id,
    customer_tier,
    city,
    _loaded_at
FROM customer_states
WHERE rn = 1

{% endsnapshot %}
