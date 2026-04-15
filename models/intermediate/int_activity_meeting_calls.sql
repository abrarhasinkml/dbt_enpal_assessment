{{
    config(
        materialized='table',
        indexes=[
            {'columns': ['pk_call_event'], 'unique': True, 'type': 'btree'},
            {'columns': ['deal_id'], 'unique': False, 'type': 'btree'},
            {'columns': ['entry_month'], 'unique': False, 'type': 'btree'}
        ]
    )
}}
 
with stage_windows as (
 
    -- Pivot stage entry timestamps for stages 2, 3, 4 per deal
    select
        deal_id,
        max(case when stage_id = 2 then stage_entered_at end) as stage_2_entered_at,
        max(case when stage_id = 3 then stage_entered_at end) as stage_3_entered_at,
        max(case when stage_id = 4 then stage_entered_at end) as stage_4_entered_at
    from {{ ref('int_deal_changes_stages') }}
    group by deal_id

),

activities as (

    select a.*, at.activity_type_name
    from {{ ref('stg_activities') }} as a
    inner join {{ ref('stg_activity_types') }} as at
        on lower(a.activity_type) = lower(at.type)
    where
        a.activity_type in ('meeting', 'sc2')

),

create_validation as (

    select
        a.*,
        case
            when
                a.activity_type = 'meeting'
                and a.due_to >= sw.stage_2_entered_at
                and (
                    a.due_to <= sw.stage_3_entered_at
                    or sw.stage_3_entered_at is null
                )
                then true
            when
                a.activity_type = 'sc2'
                and a.due_to >= sw.stage_3_entered_at
                and (
                    a.due_to <= sw.stage_4_entered_at
                    or sw.stage_4_entered_at is null
                )
                then true
            else false
        end as valid_funnel_call
    from activities as a
    left join stage_windows as sw
        on a.deal_id = sw.deal_id
    where
        -- Only include activities that occurred after the deal entered stage 2
        a.due_to >= sw.stage_2_entered_at

),

deduplicate_calls_per_window as (

    select
        *,
        row_number() over (
            partition by deal_id, activity_type
            order by due_to asc
        ) as rn
    from create_validation
    where valid_funnel_call = true

)

select
    md5(
        deal_id ||
        '-' || activity_id
    ) as pk_call_event,
    deal_id,
    activity_id,
    case
        when activity_type_name = 'Sales Call 1' then 2.1
        when activity_type_name = 'Sales Call 2' then 3.1
    end::numeric as stage_id,
    activity_type_name as stage_name,
    due_to::timestamp as stage_entered_at,
    date_trunc('month', due_to)::date as entry_month,
    done::boolean as is_done,
    --metadata
    now()::timestamp as loaded_at,
    '{{ invocation_id }}' as dbt_run_id
from deduplicate_calls_per_window
where rn = 1
