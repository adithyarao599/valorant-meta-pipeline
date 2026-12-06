/* =====================================================================
   FILE 2 (DOCKER VERSION): LOAD THE CSV FILES INTO THE RAW TABLES
   Same as 2_load_data.sql, except the file paths. Inside the container,
   docker-compose.yml shows your project's data/ folder as /data, so
   'D:/Data_Project/Valorant/data/...' becomes '/data/...'.

   Run it (PowerShell, from the project folder):
     docker compose exec -T db psql -U postgres -d valorant -f /sql/2_load_data_docker.sql

   \copy works here because psql runs INSIDE the container, so "your machine"
   (as far as \copy is concerned) is the container, which can see /data.
   ===================================================================== */

-- Stop at the first error instead of carrying on with half-loaded data.
\set ON_ERROR_STOP on

-- Empty the tables first, so running this file twice doesn't load everything twice.
TRUNCATE raw.map_scores, raw.player_stats, raw.team_agents;

-- 2025 season
\copy raw.map_scores   FROM '/data/vct_2025/matches/maps_scores.csv'          WITH (FORMAT csv, HEADER true)
\copy raw.player_stats FROM '/data/vct_2025/matches/overview.csv'             WITH (FORMAT csv, HEADER true)
\copy raw.team_agents  FROM '/data/vct_2025/agents/teams_picked_agents.csv'   WITH (FORMAT csv, HEADER true)

-- 2026 season
\copy raw.map_scores   FROM '/data/vct_2026/matches/maps_scores.csv'          WITH (FORMAT csv, HEADER true)
\copy raw.player_stats FROM '/data/vct_2026/matches/overview.csv'             WITH (FORMAT csv, HEADER true)
\copy raw.team_agents  FROM '/data/vct_2026/agents/teams_picked_agents.csv'   WITH (FORMAT csv, HEADER true)
