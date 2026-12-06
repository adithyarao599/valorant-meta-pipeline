{{ config(materialized='table') }}

-- Grain: one row per TEAM per MAP (5,720 rows = 2,860 maps x 2 teams).
-- map_played_id is the same for the two rows of one map.
with m as (
    select row_number() over (order by tournament, stage, phase, match, map) as map_played_id, *
    from {{ source('clean', 'maps') }}
),

-- UNION ALL turns each map row into two rows, one per team.
sides as (
    select map_played_id, tournament, stage, phase, match, map, winner,
           team_a as team, team_b as opponent,
           team_a_rounds as rounds_won, team_b_rounds as rounds_lost,
           team_a_attack as attack_won, team_a_defense as defense_won, team_a_overtime as overtime_won
    from m
    union all
    select map_played_id, tournament, stage, phase, match, map, winner,
           team_b, team_a,
           team_b_rounds, team_a_rounds,
           team_b_attack, team_b_defense, team_b_overtime
    from m
)

select
    row_number() over (order by s.map_played_id, tm.team_key) as map_result_key,
    s.map_played_id,
    dm.match_key,
    mp.map_key,
    tm.team_key,
    op.team_key as opponent_key,
    s.rounds_won,
    s.rounds_lost,
    s.attack_won   as attack_rounds_won,
    s.defense_won  as defense_rounds_won,
    s.overtime_won as overtime_rounds_won,
    (s.team = s.winner)::int as won
from sides s
join {{ ref('dim_tournament') }} dt on dt.tournament = s.tournament
join {{ ref('dim_match') }} dm       on dm.tournament_key = dt.tournament_key
                                   and dm.stage = s.stage and dm.phase = s.phase and dm.match_name = s.match
join {{ ref('dim_map') }} mp         on mp.map_name = s.map
join {{ ref('dim_team') }} tm        on tm.team_name = s.team
join {{ ref('dim_team') }} op        on op.team_name = s.opponent   -- dim_team joined TWICE: team and opponent
