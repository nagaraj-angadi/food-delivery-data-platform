{#- Use the schema names as written (STAGING, MARTS) instead of STAGING_MARTS. -#}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {{ (custom_schema_name or target.schema) | trim }}
{%- endmacro %}
