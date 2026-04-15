with stages as (

    select * from {{ source('postgres_public', 'stages') }}

),

base as (

    select
        stage_id::int as stage_id,
        stage_name::varchar as stage_name,
        -- metadata
        now()::timestamp as loaded_at,
        '{{ invocation_id }}' as dbt_invocation_id
    from stages

)

select * from base