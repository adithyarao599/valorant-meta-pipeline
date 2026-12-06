{{ config(materialized='table') }}

-- One row per tournament (30 rows). Season (2025 or 2026) comes with it.
select
    row_number() over (order by season, tournament) as tournament_key,
    tournament,
    season
from (
    select distinct tournament, season
    from {{ source('clean', 'maps') }}
) t
