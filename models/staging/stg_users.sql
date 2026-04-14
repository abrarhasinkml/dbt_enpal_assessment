with users as (

    select * from {{ source('postgres_public', 'users') }}

),

base as (

    select
        id::int as user_id,
        name::varchar as user_name,
        email::varchar as user_email,
        modified::timestamp as user_modified,
        -- metadata
        now()::timestamp as loaded_at,
        '{{ invocation_id }}' as dbt_invocation_id
    from users

)

select * from base
