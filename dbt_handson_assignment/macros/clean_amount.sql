{% macro clean_amount(amount) %}
    CAST(
        REPLACE(REPLACE({{ amount }}, '$', ''), ',', '')
        AS DECIMAL(12,2)
    )
{% endmacro %}