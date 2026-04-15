with fields as (

    select * from {{ source('postgres_public', 'fields') }}

),

base as (

    select
        t.id as field_id,
        t.field_key::varchar as field_key,
        t.name::varchar as name,
        v.field_value->>'id' as field_value_id,
        v.field_value->>'label' as field_value_label
    from fields as t
    left join lateral jsonb_array_elements(t.field_value_options) as v(field_value)
    on t.field_value_options is not null

)

select
    md5(
        field_id::varchar ||
        '-' || coalesce(field_value_id::varchar, 'not_applicable')
    )::varchar as pk_field_value,
    field_id,
    field_key,
    name,
    field_value_id,
    field_value_label,
    -- metadata
    now()::timestamp as loaded_at,
    '{{ invocation_id }}' as dbt_invocation_id
from base
