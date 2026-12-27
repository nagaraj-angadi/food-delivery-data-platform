{#- Every key has exactly one current version. -#}
{% test one_current_row(model, key) %}
select {{ key }}
from {{ model }}
group by {{ key }}
having sum(curr_ind) <> 1
{% endtest %}
