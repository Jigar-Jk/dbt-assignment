{% set categories = ['Electronics','Apparel','Home'] %}

SELECT
    orders.customer_id,
    {%- for cat in categories %}
    SUM(
        CASE
            WHEN products.category = '{{ cat }}'
                THEN orders.net_amount
            ELSE 0
        END
    ) AS {{ cat|lower|replace(' ','_') }}_revenue
    {%- if not loop.last %},{% endif %}
    {%- endfor %}
FROM {{ ref('stg_orders') }} orders
JOIN {{ ref('stg_products') }} products
    ON orders.product_id = products.product_id
GROUP BY
    orders.customer_id