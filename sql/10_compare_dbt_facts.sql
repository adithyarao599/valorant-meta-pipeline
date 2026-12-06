-- Compare each dbt fact with its hand-built twin, ignoring the auto-numbered surrogate key
-- (its order can differ). Every differing_rows must be 0.
SELECT 'fact_map_result' AS tbl,
  (SELECT count(*) FROM dbt_star.fact_map_result) AS dbt_rows,
  (SELECT count(*) FROM star.fact_map_result)     AS hand_rows,
  (SELECT count(*) FROM (
      SELECT map_played_id, match_key, map_key, team_key, opponent_key, rounds_won, rounds_lost, attack_rounds_won, defense_rounds_won, overtime_rounds_won, won FROM dbt_star.fact_map_result
      EXCEPT
      SELECT map_played_id, match_key, map_key, team_key, opponent_key, rounds_won, rounds_lost, attack_rounds_won, defense_rounds_won, overtime_rounds_won, won FROM star.fact_map_result) x) AS differing_rows
UNION ALL
SELECT 'fact_agent_pick',
  (SELECT count(*) FROM dbt_star.fact_agent_pick),
  (SELECT count(*) FROM star.fact_agent_pick),
  (SELECT count(*) FROM (
      SELECT match_key, map_key, team_key, agent_key, won FROM dbt_star.fact_agent_pick
      EXCEPT
      SELECT match_key, map_key, team_key, agent_key, won FROM star.fact_agent_pick) x)
UNION ALL
SELECT 'fact_first_kills',
  (SELECT count(*) FROM dbt_star.fact_first_kills),
  (SELECT count(*) FROM star.fact_first_kills),
  (SELECT count(*) FROM (
      SELECT map_played_id, match_key, map_key, team_key, first_kills, opponent_first_kills, first_kill_lead, first_kill_status, won FROM dbt_star.fact_first_kills
      EXCEPT
      SELECT map_played_id, match_key, map_key, team_key, first_kills, opponent_first_kills, first_kill_lead, first_kill_status, won FROM star.fact_first_kills) x);
