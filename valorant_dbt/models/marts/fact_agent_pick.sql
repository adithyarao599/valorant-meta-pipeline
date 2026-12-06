{{ config(materialized='table') }}

-- Grain: one row per AGENT picked by a team on a map (28,520 rows = 5,704 team-maps x 5 agents).
-- team_agents has no "match" column, so we get it from maps by matching
-- tournament + stage + phase + map + the two teams (checked: matches every team-map exactly once).
select
    row_number() over (order by dm.match_key, mp.map_key, tm.team_key, ag.agent_key) as agent_pick_key,
    dm.match_key,
    mp.map_key,
    tm.team_key,
    ag.agent_key,
    ta.won
from {{ source('clean', 'team_agents') }} ta
join {{ source('clean', 'maps') }} cm
  on cm.tournament = ta.tournament and cm.stage = ta.stage and cm.phase = ta.phase
 and cm.map = ta.map
 and ((cm.team_a = ta.team and cm.team_b = ta.opponent)
   or (cm.team_b = ta.team and cm.team_a = ta.opponent))
join {{ ref('dim_tournament') }} dt on dt.tournament = ta.tournament
join {{ ref('dim_match') }} dm       on dm.tournament_key = dt.tournament_key
                                    and dm.stage = cm.stage and dm.phase = cm.phase and dm.match_name = cm.match
join {{ ref('dim_map') }} mp         on mp.map_name = ta.map
join {{ ref('dim_team') }} tm        on tm.team_name = ta.team
join {{ ref('dim_agent') }} ag       on ag.agent_name = ta.agent
