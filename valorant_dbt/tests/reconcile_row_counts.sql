-- Reconciliation as a test: row counts must equal the numbers we verified in file 7.
-- The test FAILS if this returns any rows.
select table_name, actual, expected
from (
    select 'fact_map_result' as table_name, count(*) as actual, 5720 as expected from {{ ref('fact_map_result') }}
    union all select 'fact_agent_pick',  count(*), 28520 from {{ ref('fact_agent_pick') }}
    union all select 'fact_first_kills', count(*), 5448  from {{ ref('fact_first_kills') }}
) c
where actual <> expected
