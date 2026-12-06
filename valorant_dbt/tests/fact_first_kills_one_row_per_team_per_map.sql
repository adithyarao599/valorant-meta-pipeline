select map_played_id, team_key, count(*) as n
from {{ ref('fact_first_kills') }}
group by 1, 2
having count(*) > 1
