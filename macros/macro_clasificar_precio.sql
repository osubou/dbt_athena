{% macro clasificar_precio(columna_precio) %}
    case
        when {{ columna_precio }} < 500 then 'Económico'
        when {{ columna_precio }} between 500 and 1000 then 'Estándar'
        else 'Premium'
    end
{% endmacro %}