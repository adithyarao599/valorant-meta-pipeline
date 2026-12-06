-- Reconciliation 2 from file 7: first-kill leader won 1825 maps, lost 664, 235 maps tied.
select leader_won, leader_lost, tied_maps
from (
    select count(*) filter (where first_kill_status = 'More first kills' and won = 1) as leader_won,
           count(*) filter (where first_kill_status = 'More first kills' and won = 0) as leader_lost,
           count(distinct map_played_id) filter (where first_kill_status = 'Tied')    as tied_maps
    from {{ ref('fact_first_kills') }}
) r
where leader_won <> 1825 or leader_lost <> 664 or tied_maps <> 235
