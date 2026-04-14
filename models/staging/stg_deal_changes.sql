with deal_changes as (

    select * from {{ source('postgres_public', 'deal_changes') }}

),

base as (

    select
        deal_id::int as deal_id,
        change_time::timestamp as change_time,
        changed_field_key::varchar as changed_field_key,
        new_value::varchar as new_value,
        row_number() over (partition by deal_id, change_time) as row_num
    from deal_changes as dc

)

select
    md5(
        deal_id::varchar ||
        '-' || change_time::varchar
    )::varchar as pk_deal_change,
    deal_id,
    change_time,
    changed_field_key,
    new_value,
    -- metadata
    now()::timestamp as loaded_at,
    '{{ invocation_id }}' as dbt_invocation_id
from base
where row_num = 1