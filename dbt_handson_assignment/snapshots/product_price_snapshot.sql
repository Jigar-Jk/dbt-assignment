{% snapshot product_price_snapshot %}

{{
    config(
      target_database=target.database,
      target_schema='snapshots',
      unique_key='product_id',
      strategy='timestamp',
      updated_at='_loaded_at',
    )
}}

WITH product_states AS (
    SELECT
        TRIM(data:product_id::STRING) AS product_id,
        CAST(TRIM(data:pricing.cost_price::STRING) AS FLOAT) AS cost_price,
        CAST(TRIM(data:pricing.list_price::STRING) AS FLOAT) AS list_price,
        _loaded_at,
        ROW_NUMBER() OVER (
            PARTITION BY TRIM(data:product_id::STRING)
            ORDER BY _loaded_at DESC
        ) AS rn
    FROM {{ source('raw_streamcart', 'raw_products') }}
    WHERE TRIM(data:product_id::STRING) IS NOT NULL
)

SELECT
    product_id,
    cost_price,
    list_price,
    _loaded_at
FROM product_states
WHERE rn = 1

{% endsnapshot %}