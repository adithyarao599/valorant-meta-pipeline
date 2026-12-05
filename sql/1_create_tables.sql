/* =====================================================================
   FILE 1: CREATE TABLES
   Where to run: pgAdmin Query Tool (connected to the Valorant database),
                 or psql: \i 'D:/Data_Project/Valorant/sql/1_create_tables.sql'

   What this file does:
     1. Removes anything left over from earlier attempts (a clean start).
     2. Creates two "schemas" (folders inside the database):
          raw   = the CSV data exactly as it comes, nothing changed
          clean = the same data after we fix problems (file 4 fills it)
     3. Creates 3 empty raw tables, one for each kind of CSV file we use.

   Why every column is TEXT:
     The CSVs contain values like '62%', '1:02:40' and empty cells.
     If a column were a number type, one bad value would make the whole
     load fail. As TEXT, everything loads. We convert to numbers in file 4.
   ===================================================================== */


-- Step 1: clean start. CASCADE = also delete everything inside the schema.
-- (staging and marts were from the first, more complex version of this project.)
DROP SCHEMA IF EXISTS raw     CASCADE;
DROP SCHEMA IF EXISTS staging CASCADE;
DROP SCHEMA IF EXISTS marts   CASCADE;
DROP SCHEMA IF EXISTS clean   CASCADE;


-- Step 2: create the two schemas.
CREATE SCHEMA raw;
CREATE SCHEMA clean;


-- Step 3: the raw tables.
-- The columns must be in the SAME ORDER as the columns in the CSV file,
-- because the load in file 2 matches them by position, not by name.

-- From maps_scores.csv: one row per map played.
CREATE TABLE raw.map_scores (
    tournament       TEXT,   -- e.g. 'VCT 2025: EMEA Stage 1'
    stage            TEXT,   -- e.g. 'Group Stage', 'Playoffs'
    phase            TEXT,   -- part of the stage, e.g. 'Week 5', 'Upper Final'
    match            TEXT,   -- e.g. 'Paper Rex vs GIANTX'
    map              TEXT,   -- e.g. 'Lotus'
    team_a           TEXT,
    team_a_rounds    TEXT,   -- rounds Team A won in total (13 = won the map)
    team_a_attack    TEXT,   -- rounds Team A won while attacking
    team_a_defense   TEXT,   -- rounds Team A won while defending
    team_a_overtime  TEXT,   -- rounds Team A won in overtime (empty if no overtime)
    team_b           TEXT,
    team_b_rounds    TEXT,
    team_b_attack    TEXT,
    team_b_defense   TEXT,
    team_b_overtime  TEXT,
    duration         TEXT    -- how long the map took, e.g. '46:45' or '1:02:40'
);

-- From overview.csv: one row per player per map (plus extra rows, see file 4).
CREATE TABLE raw.player_stats (
    tournament        TEXT,
    stage             TEXT,
    phase             TEXT,
    match             TEXT,
    map               TEXT,   -- careful: also contains 'All Maps' summary rows
    player            TEXT,
    team              TEXT,
    agent             TEXT,
    rating            TEXT,   -- VLR.gg's overall performance score (1.00 = average)
    combat_score      TEXT,   -- average combat score (ACS)
    kills             TEXT,
    deaths            TEXT,
    assists           TEXT,
    kill_diff         TEXT,   -- kills minus deaths
    kast              TEXT,   -- % of rounds with a Kill, Assist, Survived or Traded
    damage_per_round  TEXT,
    headshot_pct      TEXT,
    first_kills       TEXT,   -- times this player got the first kill of a round
    first_deaths      TEXT,   -- times this player died first in a round
    first_kill_diff   TEXT,
    side              TEXT    -- 'both', 'attack' or 'defend' (see file 4)
);

-- From teams_picked_agents.csv: one row per team per map, with its 5 agents.
CREATE TABLE raw.team_agents (
    tournament  TEXT,
    stage       TEXT,
    phase       TEXT,
    map         TEXT,
    game_id     TEXT,   -- VLR.gg's id for this map (we don't need it, but it's in the file)
    team        TEXT,
    opponent    TEXT,
    result      TEXT,   -- 'win' or 'loss'
    agent_1     TEXT,
    agent_2     TEXT,
    agent_3     TEXT,
    agent_4     TEXT,
    agent_5     TEXT
);
