with activity_types as (

    select * from {{ source('postgres_public', 'activity_types') }}

),

base as (

    select
        id::int as activity_type_id,
        name::varchar as activity_type_name,
        active::boolean as active,
        type::varchar as type,
        -- metadata
        now()::timestamp as loaded_at,
        '{{ invocation_id }}' as dbt_invocation_id
    from activity_types as at

)

select * from base
