/* =====================================================================
   FILE 5: ANSWER THE QUESTIONS
   Where to run: pgAdmin Query Tool. Run ONE query at a time:
                 highlight it with the mouse, then press F5.

   Part A = warm-up queries to get comfortable (easy)
   Part B = the 3 project questions (a bit more, but every line is explained)
   ===================================================================== */


/* =====================================================================
   PART A: WARM-UP
   ===================================================================== */

-- A1. How many maps were played each season?
SELECT season, COUNT(*) AS maps_played
FROM clean.maps
GROUP BY season           -- one result row per season
ORDER BY season;


-- A2. Which maps were played the most?
SELECT map, COUNT(*) AS times_played
FROM clean.maps
GROUP BY map
ORDER BY times_played DESC;   -- DESC = biggest first


-- A3. Which teams won the most maps?
SELECT winner AS team, COUNT(*) AS maps_won
FROM clean.maps
GROUP BY winner
ORDER BY maps_won DESC
LIMIT 10;                     -- only the top 10


-- A4. Top 10 players by average rating (only players with at least 50 maps,
--     otherwise someone with 1 great map would be at the top).
SELECT
    player,
    COUNT(*)               AS maps_played,
    ROUND(AVG(rating), 2)  AS avg_rating      -- ROUND(x, 2) = 2 decimal places
FROM clean.player_stats
WHERE rating IS NOT NULL                      -- skip maps with no stats
GROUP BY player
HAVING COUNT(*) >= 50       -- HAVING = a filter applied AFTER grouping (WHERE works before)
ORDER BY avg_rating DESC
LIMIT 10;


/* =====================================================================
   PART B: THE 3 PROJECT QUESTIONS
   ===================================================================== */

-- ---------------------------------------------------------------------
-- Q1. Attack vs defense: which maps favor which side?
--
-- Idea: on every map, count all rounds won by the attacking side and all
-- rounds won by the defending side (both teams added together).
-- attack win % = attack rounds / (attack rounds + defense rounds) x 100
-- Overtime rounds are left out because they mix both sides.
-- 100.0 (not 100) makes SQL use decimals; 100 would cut 50.9 down to 50.
-- ---------------------------------------------------------------------
SELECT
    map,
    COUNT(*)                                   AS maps_played,
    SUM(team_a_attack  + team_b_attack)        AS attack_rounds_won,
    SUM(team_a_defense + team_b_defense)       AS defense_rounds_won,
    ROUND(100.0 * SUM(team_a_attack + team_b_attack)
          / SUM(team_a_attack + team_b_attack + team_a_defense + team_b_defense), 1) AS attack_win_pct
FROM clean.maps
-- 1 map in the source has no attack/defense numbers (all zero). Skip it.
WHERE team_a_attack + team_a_defense + team_b_attack + team_b_defense > 0
GROUP BY map
ORDER BY attack_win_pct DESC;


-- ---------------------------------------------------------------------
-- Q2. Does the team with more first kills win the map?
--
-- Step 1 (CTE team_first_kills): add up first kills per team per map.
-- Step 2 (CTE map_first_kills): attach those totals to each map, once for
--        team A and once for team B (that's why team_first_kills is joined twice).
-- Step 3: label every map and count the labels.
-- ---------------------------------------------------------------------
WITH team_first_kills AS (
    SELECT tournament, stage, phase, match, map, team,
           SUM(first_kills) AS first_kills
    FROM clean.player_stats
    GROUP BY tournament, stage, phase, match, map, team
),
map_first_kills AS (
    SELECT
        m.match,
        m.map,
        m.winner,
        m.team_a,
        a.first_kills AS team_a_first_kills,
        m.team_b,
        b.first_kills AS team_b_first_kills
    FROM clean.maps AS m
    JOIN team_first_kills AS a          -- team A's first kills on this map
      ON  a.tournament = m.tournament AND a.stage = m.stage AND a.phase = m.phase
      AND a.match = m.match AND a.map = m.map AND a.team = m.team_a
    JOIN team_first_kills AS b          -- team B's first kills on this map
      ON  b.tournament = m.tournament AND b.stage = m.stage AND b.phase = m.phase
      AND b.match = m.match AND b.map = m.map AND b.team = m.team_b
    -- 136 maps (mostly China league) have no player stats in the source: skip them
    WHERE a.first_kills IS NOT NULL
      AND b.first_kills IS NOT NULL
)
SELECT
    CASE
        WHEN team_a_first_kills = team_b_first_kills
            THEN 'Tie on first kills'
        WHEN (team_a_first_kills > team_b_first_kills AND winner = team_a)
          OR (team_b_first_kills > team_a_first_kills AND winner = team_b)
            THEN 'Team with more first kills WON'
        ELSE 'Team with more first kills LOST'
    END AS outcome,
    COUNT(*) AS maps,
    ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM map_first_kills), 1) AS pct_of_maps
FROM map_first_kills
GROUP BY outcome
ORDER BY maps DESC;


-- ---------------------------------------------------------------------
-- Q3. Agent meta: which agents are picked most, and which actually win?
--
-- Every row in clean.team_agents = one team played this agent on one map.
-- times_picked = number of rows for the agent
-- win_pct      = AVG(won) x 100. Because won is 1 or 0, its average is
--                exactly the share of maps won. (e.g. 1,1,0,1 -> 0.75 -> 75%)
-- pick_rate    = times_picked / all team-maps. Each team-map has 5 rows
--                (5 agents), so all team-maps = total rows / 5.
-- HAVING COUNT(*) >= 50 hides rarely played agents (too few games to trust).
-- ---------------------------------------------------------------------
SELECT
    agent,
    COUNT(*)                     AS times_picked,
    SUM(won)                     AS maps_won,
    ROUND(100.0 * AVG(won), 1)   AS win_pct,
    ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) / 5 FROM clean.team_agents), 1) AS pick_rate_pct
FROM clean.team_agents
GROUP BY agent
HAVING COUNT(*) >= 50
ORDER BY times_picked DESC;
