/* =====================================================================
   FILE 3: CHECK THE LOAD WORKED
   Where to run: pgAdmin Query Tool. Run one query at a time
                 (highlight it, press F5).

   Why check? A load can "succeed" but bring in the wrong number of rows
   (wrong file, a file loaded twice, a cut-off file). Counting rows and
   comparing with the CSV files is the first thing a data engineer does.
   ===================================================================== */


-- Query 1: row counts. All three should say OK.
-- (Expected numbers = rows in the 2025 CSV + rows in the 2026 CSV.)
SELECT 'map_scores'   AS table_name, COUNT(*) AS rows_loaded, 2865   AS rows_expected FROM raw.map_scores
UNION ALL
SELECT 'player_stats',               COUNT(*),               119421                  FROM raw.player_stats
UNION ALL
SELECT 'team_agents',                COUNT(*),               5704                    FROM raw.team_agents;


-- Query 2: look at a few rows of each table. Get to know your data!
SELECT * FROM raw.map_scores   LIMIT 10;
SELECT * FROM raw.player_stats LIMIT 10;
SELECT * FROM raw.team_agents  LIMIT 10;


-- Query 3: what values does a column have? (DISTINCT = each value once)
-- This is how we discovered most of the problems fixed in file 4.
SELECT DISTINCT stage FROM raw.map_scores;     -- spot 'Showmatch'
SELECT DISTINCT side  FROM raw.player_stats;   -- 'both', 'attack', 'defend'
SELECT map, COUNT(*) FROM raw.player_stats GROUP BY map ORDER BY COUNT(*) DESC;  -- spot 'All Maps'
