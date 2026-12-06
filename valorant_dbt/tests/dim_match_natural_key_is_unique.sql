-- A singular test: dbt FAILS the test if this query returns any rows.
-- Same idea as the UNIQUE (tournament_key, stage, phase, match_name) constraint in file 7.
select tournament_key, stage, phase, match_name, count(*) as n
from {{ ref('dim_match') }}
group by 1, 2, 3, 4
having count(*) > 1
