{{ config(materialized='table') }}

-- One row per match (1,120 rows). Identified by tournament + stage + phase + match name.
-- ref('dim_tournament') tells dbt: build dim_tournament FIRST, then this model.
select
    row_number() over (order by t.tournament_key, m.stage, m.phase, m.match) as match_key,
    t.tournament_key,
    m.stage,
    m.phase,
    m.match as match_name
from (
    select distinct tournament, stage, phase, match
    from {{ source('clean', 'maps') }}
) m
join {{ ref('dim_tournament') }} t
  on t.tournament = m.tournament
