{{ config(materialized='table') }}

-- Grain: one row per TEAM per MAP that has player stats (5,448 rows = 2,724 maps x 2 teams).
-- A team's first kills on a map = the sum of its players' first kills.
-- first_kill_lead is from THIS team's point of view: positive = more first kills than the opponent.
with fk as (
    select tournament, stage, phase, match, map, team, sum(first_kills) as first_kills
    from {{ source('clean', 'player_stats') }}
    group by tournament, stage, phase, match, map, team
)

select
    row_number() over (order by f.map_played_id, f.team_key) as first_kill_key,
    f.map_played_id,
    f.match_key,
    f.map_key,
    f.team_key,
    a.first_kills,
    b.first_kills as opponent_first_kills,
    a.first_kills - b.first_kills as first_kill_lead,
    case when a.first_kills > b.first_kills then 'More first kills'
         when a.first_kills < b.first_kills then 'Fewer first kills'
         else 'Tied' end as first_kill_status,
    f.won
-- ref('fact_map_result'): dbt builds that table first. We reuse its map_played_id so a map's rows still line up.
from {{ ref('fact_map_result') }} f
join {{ ref('dim_match') }} dm      on dm.match_key = f.match_key
join {{ ref('dim_tournament') }} dt on dt.tournament_key = dm.tournament_key
join {{ ref('dim_map') }} mp        on mp.map_key = f.map_key
join {{ ref('dim_team') }} tm       on tm.team_key = f.team_key
join {{ ref('dim_team') }} op       on op.team_key = f.opponent_key
join fk a on a.tournament = dt.tournament and a.stage = dm.stage and a.phase = dm.phase
         and a.match = dm.match_name and a.map = mp.map_name and a.team = tm.team_name
join fk b on b.tournament = dt.tournament and b.stage = dm.stage and b.phase = dm.phase
         and b.match = dm.match_name and b.map = mp.map_name and b.team = op.team_name
where a.first_kills is not null
  and b.first_kills is not null
