{{
    config(
        indexes=[
            {'columns': ['pk_funnel_event'], 'unique': True, 'type': 'btree'},
            {'columns': ['entry_month'], 'unique': False, 'type': 'btree'},
            {'columns': ['funnel_step_number'], 'unique': False, 'type': 'btree'}
        ]
    )
}}

with int_activity_meeting_calls as (

    select
        pk_call_event as pk_funnel_event,
        deal_id,
        stage_id,
        stage_name as funnel_step_name,
        stage_entered_at,
        entry_month,
        'activity' as event_type
    from {{ ref('int_activity_meeting_calls') }}

),

int_deal_changes_stages as (

    select
        pk_deal_stage_change as pk_funnel_event,
        deal_id,
        stage_id::numeric as stage_id,
        stage_name as funnel_step_name,
        stage_entered_at,
        entry_month,
        'deal_stage' as event_type
    from {{ ref('int_deal_changes_stages') }}

),

base as (

    select * from int_activity_meeting_calls
    union all
    select * from int_deal_changes_stages

)

select
    pk_funnel_event,
    deal_id,
    stage_id as funnel_step_number,
    funnel_step_name,
    stage_entered_at,
    entry_month,
    event_type,
    --metadata
    now()::timestamp as loaded_at,
    '{{ invocation_id }}' as dbt_run_id
from base