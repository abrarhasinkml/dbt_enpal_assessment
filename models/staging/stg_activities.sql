with activities as (
    
    select * from {{ source('postgres_public', 'activity') }}

),

final as (

    select
        md5( 
            activity_id::varchar
            || '-'::varchar || deal_id::varchar
        ) as pk_activity_deal,
        activity_id::int as activity_id,
        type::varchar as activity_type,
        assigned_to_user::int as assigned_user,
        deal_id::int as deal_id,
        done::boolean as done,
        due_to::timestamp as due_to,
        row_number() over (partition by activity_id, deal_id) as row_num
    from activities as a
    

)

select
    pk_activity_deal,
    activity_id,
    activity_type,
    assigned_user,
    deal_id,
    done,
    due_to,
    --metadata
    now()::timestamp as loaded_at,
    '{{ invocation_id }}' as dbt_invocation_id
from final
where row_num = 1
