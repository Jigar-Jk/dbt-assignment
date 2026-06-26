{{
  config(
    database = 'streamcar',
    schema = 'ANALYTICS_STREAMCART',
    )
}}
WITH import_products AS (
    SELECT *
    FROM {{ source('raw_streamcart', 'raw_products') }}
),

deduped_products AS (
    SELECT
        data,
        _loaded_at,
        ROW_NUMBER() OVER (
            PARTITION BY TRIM(data:product_id::STRING)
            ORDER BY _loaded_at DESC
        ) AS rn
    FROM import_products
    QUALIFY rn = 1
),

flattened_products AS (
    SELECT
        data,
        _loaded_at,
        tag.value AS tag_value
    FROM deduped_products,
        LATERAL FLATTEN(input => data:tags) tag
),

cleaned_products AS (
    SELECT
        TRIM(data:product_id::STRING) AS product_id,
        TRIM(data:name::STRING) AS product_name,
        INITCAP(LOWER(TRIM(data:category::STRING))) AS category,
        LOWER(TRIM(data:sub_category::STRING)) AS sub_category,
        INITCAP(LOWER(TRIM(data:brand::STRING))) AS brand,
        CASE
            WHEN LOWER(TRIM(data:is_available::STRING)) IN ('1', 'yes', 'true') THEN TRUE
            ELSE FALSE
        END AS is_available,
        LISTAGG(TRIM(tag_value::STRING), ',') WITHIN GROUP (ORDER BY TRIM(tag_value::STRING)) AS tags,
        CAST(TRIM(data:specs.weight_kg::STRING) AS FLOAT) AS weight_kg,
        CAST(TRIM(data:specs.warranty_yr::STRING) AS INTEGER) AS warranty_years,
        CAST(TRIM(data:pricing.cost_price::STRING) AS FLOAT) AS cost_price,
        CAST(TRIM(data:pricing.list_price::STRING) AS FLOAT) AS list_price,
        CAST(TRIM(data:stock.qty_on_hand::STRING) AS INTEGER) AS qty_on_hand,
        CAST(TRIM(data:stock.reorder_lvl::STRING) AS INTEGER) AS reorder_level,
        UPPER(TRIM(data:stock.warehouse::STRING)) AS warehouse_code,
        ROUND(
            (CAST(TRIM(data:pricing.list_price::STRING) AS FLOAT) - CAST(TRIM(data:pricing.cost_price::STRING) AS FLOAT))
            / NULLIF(CAST(TRIM(data:pricing.list_price::STRING) AS FLOAT), 0)
            * 100,
            2
        ) AS margin_pct,
        CASE
            WHEN CAST(TRIM(data:stock.qty_on_hand::STRING) AS INTEGER) <= CAST(TRIM(data:stock.reorder_lvl::STRING) AS INTEGER)
                THEN TRUE
            ELSE FALSE
        END AS is_low_stock
    FROM flattened_products
    GROUP BY
        TRIM(data:product_id::STRING),
        TRIM(data:name::STRING),
        INITCAP(LOWER(TRIM(data:category::STRING))),
        LOWER(TRIM(data:sub_category::STRING)),
        INITCAP(LOWER(TRIM(data:brand::STRING))),
        CASE
            WHEN LOWER(TRIM(data:is_available::STRING)) IN ('1', 'yes', 'true') THEN TRUE
            ELSE FALSE
        END,
        CAST(TRIM(data:specs.weight_kg::STRING) AS FLOAT),
        CAST(TRIM(data:specs.warranty_yr::STRING) AS INTEGER),
        CAST(TRIM(data:pricing.cost_price::STRING) AS FLOAT),
        CAST(TRIM(data:pricing.list_price::STRING) AS FLOAT),
        CAST(TRIM(data:stock.qty_on_hand::STRING) AS INTEGER),
        CAST(TRIM(data:stock.reorder_lvl::STRING) AS INTEGER),
        UPPER(TRIM(data:stock.warehouse::STRING))
)

SELECT *
FROM cleaned_products