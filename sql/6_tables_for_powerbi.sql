/* =====================================================================
   FILE 6: ONE EXTRA TABLE FOR POWER BI
   Where to run: pgAdmin Query Tool (whole file, F5), after file 4.

   Why this file?
     Question 2 (first kills) needs two tables joined together, the same
     table joined twice, and an if/else label. That is easy in SQL but
     awkward in Power BI's DAX language.
     Rule of thumb: do the heavy logic in SQL, keep Power BI for showing results.
     So we save the answer to Q2 as a ready-made table: one row per map.
   ===================================================================== */

DROP TABLE IF EXISTS clean.map_first_kills;

CREATE TABLE clean.map_first_kills AS
WITH team_first_kills AS (
    SELECT tournament, stage, phase, match, map, team,
           SUM(first_kills) AS first_kills
    FROM clean.player_stats
    GROUP BY tournament, stage, phase, match, map, team
)
SELECT
    m.season,
    m.tournament,
    m.match,
    m.map,
    m.winner,
    m.team_a,
    a.first_kills AS team_a_first_kills,
    m.team_b,
    b.first_kills AS team_b_first_kills,
    -- how big was the first-kill lead? ABS = remove the minus sign (-3 becomes 3)
    ABS(a.first_kills - b.first_kills) AS first_kill_lead,
    CASE
        WHEN a.first_kills = b.first_kills
            THEN 'Tie on first kills'
        WHEN (a.first_kills > b.first_kills AND m.winner = m.team_a)
          OR (b.first_kills > a.first_kills AND m.winner = m.team_b)
            THEN 'More first kills WON'
        ELSE 'More first kills LOST'
    END AS outcome
FROM clean.maps AS m
JOIN team_first_kills AS a
  ON  a.tournament = m.tournament AND a.stage = m.stage AND a.phase = m.phase
  AND a.match = m.match AND a.map = m.map AND a.team = m.team_a
JOIN team_first_kills AS b
  ON  b.tournament = m.tournament AND b.stage = m.stage AND b.phase = m.phase
  AND b.match = m.match AND b.map = m.map AND b.team = m.team_b
WHERE a.first_kills IS NOT NULL      -- skip the 136 maps with no player stats
  AND b.first_kills IS NOT NULL;


-- CHECK: expected 2,724 maps -> WON 1825 | LOST 664 | Tie 235
SELECT outcome, COUNT(*) AS maps
FROM clean.map_first_kills
GROUP BY outcome
ORDER BY maps DESC;
