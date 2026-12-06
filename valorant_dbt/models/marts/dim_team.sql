{{ config(materialized='table') }}

-- One row per team (67 rows). Teams appear in 4 columns across 2 tables, so we UNION them.
-- UNION (not UNION ALL) removes duplicates.
select
    row_number() over (order by team) as team_key,
    team as team_name
from (
    select team_a as team from {{ source('clean', 'maps') }}
    union select team_b    from {{ source('clean', 'maps') }}
    union select team      from {{ source('clean', 'team_agents') }}
    union select opponent  from {{ source('clean', 'team_agents') }}
) x
