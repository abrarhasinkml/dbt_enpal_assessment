{{
    config(
        indexes = [
            {'columns': ['pk_deal_stage_change'], 'unique': True, 'type': 'btree'},
            {'columns': ['deal_id'], 'unique': False, 'type': 'btree'},
            {'columns': ['stage_entered_at'], 'unique': False, 'type': 'btree'},
        ]    
    )
}}

with stage_changes as (

    select
        deal_id,
        new_value::integer as stage_id,
        change_time as stage_entered_at,
        'stage_transition' as change_type
    from {{ ref('stg_deal_changes') }}
    where
        changed_field_key = 'stage_id'
        and new_value::integer != 1

),

deal_creations as (

    select
        deal_id,
        1::integer as stage_id,
        new_value::timestamp as stage_entered_at,
        'deal_created' as change_type,
        row_number() over (partition by deal_id order by new_value::timestamp asc) as rn
    from {{ ref('stg_deal_changes') }}
    where
        changed_field_key = 'add_time'

),

combine_changes as (

    select deal_id, stage_id, stage_entered_at, change_type from stage_changes
    union all
    select deal_id, stage_id, stage_entered_at, change_type from deal_creations where rn = 1

),

final as (

    select
        md5(
            cc.deal_id::varchar ||
            '-' || cc.stage_id::varchar ||
            '-' || cc.stage_entered_at::varchar
        ) as pk_deal_stage_change,
        cc.deal_id,
        cc.stage_id,
        stg.stage_name,
        cc.stage_entered_at,
        date_trunc('month', cc.stage_entered_at)::date as entry_month,
        cc.change_type,
        -- metadata
        now()::timestamp as loaded_at,
        '{{ invocation_id }}' as dbt_run_id
    from combine_changes as cc
    left join {{ ref('stg_stages') }} as stg
        on cc.stage_id = stg.stage_id

)

select * from final