-- Fails if a team appears twice on the same map (same as UNIQUE (map_played_id, team_key) in file 7).
select map_played_id, team_key, count(*) as n
from {{ ref('fact_map_result') }}
group by 1, 2
having count(*) > 1
