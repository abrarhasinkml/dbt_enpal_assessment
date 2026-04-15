with fct_pipedrive_funnelsteps as (
    select
        entry_month as month,
        funnel_step_name as kpi_name,
        funnel_step_number as funnel_step,
        count(distinct deal_id) as deals_count
    from {{ ref('fct_pipedrive_funnelsteps') }}
    group by 1, 2, 3
)

select * from fct_pipedrive_funnelsteps
order by month asc, funnel_step asc