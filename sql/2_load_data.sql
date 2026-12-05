/* =====================================================================
   FILE 2: LOAD THE CSV FILES INTO THE RAW TABLES
   Where to run: psql ONLY (Start menu -> "SQL Shell (psql)"), connected to Valorant:
                 \i 'D:/Data_Project/Valorant/sql/2_load_data.sql'

   Why psql and not pgAdmin?
     \copy is a psql command, not real SQL. It reads a file from YOUR laptop
     and sends it to the database. pgAdmin doesn't understand it.
     (Plain COPY without the backslash also exists, but it reads files from the
     database SERVER's disk and needs admin rights, so \copy is easier.)

   What the options mean:
     FORMAT csv   = the file is comma-separated, and values with commas in them
                    are wrapped in "quotes" (e.g. "brimstone, omen")
     HEADER true  = skip the first line (it has column names, not data)

   2025 and 2026 go into the SAME tables. The year is part of the
   tournament name ('VCT 2025: ...'), so we can still tell them apart.
   ===================================================================== */

-- Stop at the first error instead of carrying on with half-loaded data.
\set ON_ERROR_STOP on

-- Empty the tables first, so running this file twice doesn't load everything twice.
TRUNCATE raw.map_scores, raw.player_stats, raw.team_agents;

-- 2025 season
\copy raw.map_scores   FROM 'D:/Data_Project/Valorant/data/vct_2025/matches/maps_scores.csv'          WITH (FORMAT csv, HEADER true)
\copy raw.player_stats FROM 'D:/Data_Project/Valorant/data/vct_2025/matches/overview.csv'             WITH (FORMAT csv, HEADER true)
\copy raw.team_agents  FROM 'D:/Data_Project/Valorant/data/vct_2025/agents/teams_picked_agents.csv'   WITH (FORMAT csv, HEADER true)

-- 2026 season
\copy raw.map_scores   FROM 'D:/Data_Project/Valorant/data/vct_2026/matches/maps_scores.csv'          WITH (FORMAT csv, HEADER true)
\copy raw.player_stats FROM 'D:/Data_Project/Valorant/data/vct_2026/matches/overview.csv'             WITH (FORMAT csv, HEADER true)
\copy raw.team_agents  FROM 'D:/Data_Project/Valorant/data/vct_2026/agents/teams_picked_agents.csv'   WITH (FORMAT csv, HEADER true)
