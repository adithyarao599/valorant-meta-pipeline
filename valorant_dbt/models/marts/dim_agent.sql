{{ config(materialized='table') }}

-- One row per agent (29 rows).
select
    row_number() over (order by agent) as agent_key,
    agent as agent_name
from (
    select distinct agent
    from {{ source('clean', 'team_agents') }}
) a
