{% macro parse_date_flexible(col, format1, format2) %}
    case
        when {{ col }} like '__/__/____%'
            then to_date({{ col }}, '{{ format1 }}')
        else
            to_date({{ col }}, '{{ format2 }}')
    end
{% endmacro %}