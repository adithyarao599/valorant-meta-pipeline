/* =====================================================================
   FILE 7: STAR SCHEMA  (schema "star")
   Where to run: pgAdmin (Query Tool: open the file, press F5), or from PowerShell:
                 docker compose exec -T db psql -U postgres -d valorant -v ON_ERROR_STOP=1 -f /sql/7_star_schema.sql
   Needs: file 4 has been run (it reads from the clean tables), and you must be connected to the
          database that HAS the clean tables (Docker one: localhost, port 5433).

   WHAT IS A STAR SCHEMA?
     Instead of one wide table with names repeated thousands of times, you split the data in two kinds of tables:
       FACT tables       = events you count or add up (one row per thing that happened).
                           They hold numbers + keys (ids) that point to the dimensions.
       DIMENSION tables  = the descriptive things: who / what / where (one row per team, per map, ...).
     Draw the fact in the middle and the dimensions around it, and it looks like a star.

                      dim_tournament
                            |
          dim_team --- fact_map_result --- dim_map          fact_agent_pick --- dim_agent
                            |                                  (also links to dim_team,
                        dim_match                               dim_map, dim_match)
                  (fact_first_kills links to dim_match, dim_map and dim_team the same way)

   WHY BOTHER, when the clean tables already work?
     - Each name is stored ONCE (a team called "Paper Rex" exists in one row, not 400 rows).
     - Joins are clean and predictable: every question is "fact JOIN a few dimensions".
     - Power BI relationships and dbt models (later phases) expect exactly this shape.
     - Interviewers ask about it. Honest note: for 60k rows it's not NEEDED, it's here to learn and show the modelling skill.

   KEYS:
     PRIMARY KEY = the column that identifies a row (unique, never empty).
     FOREIGN KEY = a column that must match a primary key in another table. The database REFUSES a fact row
                   pointing to a team that doesn't exist, so a successful load proves every link is valid.
     "Surrogate key" = an auto-numbered id (1, 2, 3...) we create ourselves, instead of using names as ids.

   GRAIN (the most important decision): what does ONE row of the fact table mean?
     fact_map_result : one row per TEAM per MAP played  -> 2 rows per map (5,720 rows for 2,860 maps)
     fact_agent_pick : one row per AGENT picked by a team on a map -> 5 rows per team-map (28,520 rows)
     fact_first_kills: one row per TEAM per MAP that has player stats -> 2 rows per map (5,448 rows for 2,724 maps)
   ===================================================================== */

-- (No "\set ON_ERROR_STOP" line here: that is a psql-only command and pgAdmin would fail on it.
--  When using psql, pass -v ON_ERROR_STOP=1 instead, as shown above.)

-- Rebuild from scratch every time (idempotent, like file 1).
DROP SCHEMA IF EXISTS star CASCADE;
CREATE SCHEMA star;

-- ---------------------------------------------------------------------
-- DIMENSIONS
-- GENERATED ALWAYS AS IDENTITY = the database numbers the rows 1, 2, 3... for us.
-- ---------------------------------------------------------------------
CREATE TABLE star.dim_tournament (
    tournament_key  INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    tournament      TEXT NOT NULL UNIQUE,
    season          INT  NOT NULL
);

CREATE TABLE star.dim_match (
    match_key       INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    tournament_key  INT  NOT NULL REFERENCES star.dim_tournament (tournament_key),
    stage           TEXT NOT NULL,
    phase           TEXT NOT NULL,
    match_name      TEXT NOT NULL,          -- e.g. 'Paper Rex vs Xi Lai Gaming'
    UNIQUE (tournament_key, stage, phase, match_name)
);

CREATE TABLE star.dim_map (
    map_key   INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    map_name  TEXT NOT NULL UNIQUE
);

CREATE TABLE star.dim_team (
    team_key   INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    team_name  TEXT NOT NULL UNIQUE
);

CREATE TABLE star.dim_agent (
    agent_key   INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    agent_name  TEXT NOT NULL UNIQUE
);

INSERT INTO star.dim_tournament (tournament, season)
SELECT DISTINCT tournament, season FROM clean.maps ORDER BY season, tournament;

INSERT INTO star.dim_match (tournament_key, stage, phase, match_name)
SELECT DISTINCT t.tournament_key, m.stage, m.phase, m.match
FROM clean.maps m
JOIN star.dim_tournament t ON t.tournament = m.tournament
ORDER BY t.tournament_key, m.stage, m.phase, m.match;

INSERT INTO star.dim_map (map_name)
SELECT DISTINCT map FROM clean.maps ORDER BY map;

-- Teams appear in 4 columns across 2 tables. UNION (not UNION ALL) removes duplicates.
INSERT INTO star.dim_team (team_name)
SELECT team FROM (
    SELECT team_a AS team FROM clean.maps
    UNION SELECT team_b FROM clean.maps
    UNION SELECT team FROM clean.team_agents
    UNION SELECT opponent FROM clean.team_agents
) x ORDER BY team;

INSERT INTO star.dim_agent (agent_name)
SELECT DISTINCT agent FROM clean.team_agents ORDER BY agent;

-- ---------------------------------------------------------------------
-- FACT 1: one row per team per map
-- map_played_id is the SAME for the two rows of one map. It lets you put a map's two rows back together.
-- ---------------------------------------------------------------------
CREATE TABLE star.fact_map_result (
    map_result_key      INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    map_played_id       INT NOT NULL,
    match_key           INT NOT NULL REFERENCES star.dim_match (match_key),
    map_key             INT NOT NULL REFERENCES star.dim_map (map_key),
    team_key            INT NOT NULL REFERENCES star.dim_team (team_key),
    opponent_key        INT NOT NULL REFERENCES star.dim_team (team_key),
    rounds_won          INT NOT NULL,       -- all rounds the team won, overtime included
    rounds_lost         INT NOT NULL,
    attack_rounds_won   INT NOT NULL,       -- regulation rounds won while attacking
    defense_rounds_won  INT NOT NULL,       -- regulation rounds won while defending
    overtime_rounds_won INT NOT NULL,
    won                 INT NOT NULL CHECK (won IN (0, 1)),   -- 1 = team won the map
    UNIQUE (map_played_id, team_key)
);

-- Step 1: give every map an id. Step 2: UNION ALL turns each map row into two rows, one per team.
WITH m AS (
    SELECT ROW_NUMBER() OVER (ORDER BY tournament, stage, phase, match, map) AS map_played_id, *
    FROM clean.maps
),
sides AS (
    SELECT map_played_id, tournament, stage, phase, match, map, winner,
           team_a AS team, team_b AS opponent,
           team_a_rounds AS rounds_won, team_b_rounds AS rounds_lost,
           team_a_attack AS attack_won, team_a_defense AS defense_won, team_a_overtime AS overtime_won
    FROM m
    UNION ALL
    SELECT map_played_id, tournament, stage, phase, match, map, winner,
           team_b, team_a,
           team_b_rounds, team_a_rounds,
           team_b_attack, team_b_defense, team_b_overtime
    FROM m
)
INSERT INTO star.fact_map_result
    (map_played_id, match_key, map_key, team_key, opponent_key,
     rounds_won, rounds_lost, attack_rounds_won, defense_rounds_won, overtime_rounds_won, won)
SELECT s.map_played_id, dm.match_key, mp.map_key, tm.team_key, op.team_key,
       s.rounds_won, s.rounds_lost, s.attack_won, s.defense_won, s.overtime_won,
       (s.team = s.winner)::INT
FROM sides s
JOIN star.dim_tournament dt ON dt.tournament = s.tournament
JOIN star.dim_match dm      ON dm.tournament_key = dt.tournament_key
                           AND dm.stage = s.stage AND dm.phase = s.phase AND dm.match_name = s.match
JOIN star.dim_map mp        ON mp.map_name = s.map
JOIN star.dim_team tm       ON tm.team_name = s.team
JOIN star.dim_team op       ON op.team_name = s.opponent;      -- dim_team joined TWICE: once as team, once as opponent

-- ---------------------------------------------------------------------
-- FACT 2: one row per agent pick
-- clean.team_agents has no "match" column, so we get it from clean.maps by matching
-- tournament + stage + phase + map + the two teams (checked: this matches all 5,704 team-maps exactly once).
-- ---------------------------------------------------------------------
CREATE TABLE star.fact_agent_pick (
    agent_pick_key  INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    match_key       INT NOT NULL REFERENCES star.dim_match (match_key),
    map_key         INT NOT NULL REFERENCES star.dim_map (map_key),
    team_key        INT NOT NULL REFERENCES star.dim_team (team_key),
    agent_key       INT NOT NULL REFERENCES star.dim_agent (agent_key),
    won             INT NOT NULL CHECK (won IN (0, 1))
);

INSERT INTO star.fact_agent_pick (match_key, map_key, team_key, agent_key, won)
SELECT dm.match_key, mp.map_key, tm.team_key, ag.agent_key, ta.won
FROM clean.team_agents ta
JOIN clean.maps cm          ON cm.tournament = ta.tournament AND cm.stage = ta.stage AND cm.phase = ta.phase
                           AND cm.map = ta.map
                           AND ((cm.team_a = ta.team AND cm.team_b = ta.opponent)
                             OR (cm.team_b = ta.team AND cm.team_a = ta.opponent))
JOIN star.dim_tournament dt ON dt.tournament = ta.tournament
JOIN star.dim_match dm      ON dm.tournament_key = dt.tournament_key
                           AND dm.stage = cm.stage AND dm.phase = cm.phase AND dm.match_name = cm.match
JOIN star.dim_map mp        ON mp.map_name = ta.map
JOIN star.dim_team tm       ON tm.team_name = ta.team
JOIN star.dim_agent ag      ON ag.agent_name = ta.agent;


-- ---------------------------------------------------------------------
-- FACT 3: first kills (added for the Power BI first-kill page)
-- One row per team per map, for the 2,724 maps that have player stats (the other 136 have none: see DQ9).
-- Built from the player rows: a team's first kills on a map = the sum of its players' first kills.
-- first_kill_lead is from THIS team's point of view: positive = this team got more first kills, 0 = tie, negative = fewer.
-- So each map has one 'More first kills' row (the leader) and one 'Fewer first kills' row, or two 'Tied' rows.
-- Win % of the first-kill leader = 'More first kills' rows that won / all 'More first kills' rows.
-- map_played_id is copied from fact_map_result, so a map's rows still match across the two facts.
-- ---------------------------------------------------------------------
CREATE TABLE star.fact_first_kills (
    first_kill_key        INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    map_played_id         INT NOT NULL,
    match_key             INT NOT NULL REFERENCES star.dim_match (match_key),
    map_key               INT NOT NULL REFERENCES star.dim_map (map_key),
    team_key              INT NOT NULL REFERENCES star.dim_team (team_key),
    first_kills           INT NOT NULL,
    opponent_first_kills  INT NOT NULL,
    first_kill_lead       INT NOT NULL,
    first_kill_status     TEXT NOT NULL,   -- 'More first kills' / 'Fewer first kills' / 'Tied' (a label that Power BI measures can filter on)
    won                   INT NOT NULL CHECK (won IN (0, 1)),
    UNIQUE (map_played_id, team_key)
);

WITH fk AS (
    SELECT tournament, stage, phase, match, map, team, SUM(first_kills) AS first_kills
    FROM clean.player_stats
    GROUP BY tournament, stage, phase, match, map, team
)
INSERT INTO star.fact_first_kills
    (map_played_id, match_key, map_key, team_key, first_kills, opponent_first_kills, first_kill_lead, first_kill_status, won)
SELECT f.map_played_id, f.match_key, f.map_key, f.team_key,
       a.first_kills, b.first_kills, a.first_kills - b.first_kills,
       CASE WHEN a.first_kills > b.first_kills THEN 'More first kills'
            WHEN a.first_kills < b.first_kills THEN 'Fewer first kills'
            ELSE 'Tied' END,
       f.won
FROM star.fact_map_result f
JOIN star.dim_match dm      ON dm.match_key = f.match_key
JOIN star.dim_tournament dt ON dt.tournament_key = dm.tournament_key
JOIN star.dim_map mp        ON mp.map_key = f.map_key
JOIN star.dim_team tm       ON tm.team_key = f.team_key
JOIN star.dim_team op       ON op.team_key = f.opponent_key
JOIN fk a ON a.tournament = dt.tournament AND a.stage = dm.stage AND a.phase = dm.phase
         AND a.match = dm.match_name AND a.map = mp.map_name AND a.team = tm.team_name
JOIN fk b ON b.tournament = dt.tournament AND b.stage = dm.stage AND b.phase = dm.phase
         AND b.match = dm.match_name AND b.map = mp.map_name AND b.team = op.team_name
WHERE a.first_kills IS NOT NULL
  AND b.first_kills IS NOT NULL;

-- ---------------------------------------------------------------------
-- CHECKS (expected values in the last column)
-- ---------------------------------------------------------------------
SELECT 'dim_tournament' AS table_name, COUNT(*) AS rows_count, 30    AS expected FROM star.dim_tournament
UNION ALL SELECT 'dim_match',        COUNT(*), 1120  FROM star.dim_match
UNION ALL SELECT 'dim_map',          COUNT(*), 13    FROM star.dim_map
UNION ALL SELECT 'dim_team',         COUNT(*), 67    FROM star.dim_team
UNION ALL SELECT 'dim_agent',        COUNT(*), 29    FROM star.dim_agent
UNION ALL SELECT 'fact_map_result',  COUNT(*), 5720  FROM star.fact_map_result
UNION ALL SELECT 'fact_agent_pick',  COUNT(*), 28520 FROM star.fact_agent_pick
UNION ALL SELECT 'fact_first_kills', COUNT(*), 5448  FROM star.fact_first_kills;

-- Reconciliation: Q1 (attack win % per map) must give the same answer from the star schema as before.
SELECT dmap.map_name,
       ROUND(100.0 * SUM(f.attack_rounds_won) / SUM(f.attack_rounds_won + f.defense_rounds_won), 1) AS attack_win_pct
FROM star.fact_map_result f
JOIN star.dim_map dmap ON dmap.map_key = f.map_key
GROUP BY dmap.map_name
ORDER BY attack_win_pct DESC;

-- Reconciliation 2: Q2 (first-kill leader wins) from the star schema. Expect WON 1825 | LOST 664 | Tie 235 maps.
SELECT COUNT(*) FILTER (WHERE first_kill_status = 'More first kills' AND won = 1) AS leader_won,
       COUNT(*) FILTER (WHERE first_kill_status = 'More first kills' AND won = 0) AS leader_lost,
       COUNT(DISTINCT map_played_id) FILTER (WHERE first_kill_status = 'Tied')    AS tied_maps
FROM star.fact_first_kills;

-- Expect (query 1): Bind 51.3, Split 50.9, Summit 50.7, Lotus 50.6, Icebox 50.5, Corrode 50.2, Pearl 49.8,
--         Abyss 49.6, Breeze 49.6, Fracture 49.5, Ascent / Sunset / Haven 49.3
