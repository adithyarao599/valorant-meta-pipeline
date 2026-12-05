/* =====================================================================
   FILE 4: CLEAN THE DATA
   Where to run: pgAdmin Query Tool (run the whole file with F5),
                 or psql: \i 'D:/Data_Project/Valorant/sql/4_clean_data.sql'

   What this file does:
     Reads the 3 raw tables, fixes their problems and saves the result
     as 3 new tables in the "clean" schema. The raw tables are never changed,
     so if we make a mistake here we can simply fix this file and run it again.

   The problems we fix (each one was found by looking at the data, see LEARNING_LOG.md):
     FIX 1  Remove showmatches: fun exhibition games, not real competition.
     FIX 2  Turn TEXT into numbers: '13' -> 13, '62%' -> 62, '4.0' -> 4.
     FIX 3  Empty cells '' become NULL (= "unknown"), never 0.
     FIX 4  The team NRG is wrongly called 'Mega Minors' in the source data.
     FIX 5  player_stats has 3 rows per player per map (both / attack / defend)
            plus 'All Maps' total rows. We keep only side = 'both' on real maps,
            otherwise every stat would be counted about 3 times.
     FIX 6  team_agents has the 5 agents side by side in 5 columns. We turn
            them into 5 rows (one agent per row) so we can GROUP BY agent.
     FIX 7  Agent names are 'Killjoy' in one file and 'killjoy' in another:
            make them all lowercase.

   Key SQL ideas used here:
     CREATE TABLE ... AS SELECT   = save the result of a query as a new table
     CAST(x AS INT)               = convert x to a whole number
     NULLIF(x, '')                = if x is an empty string, make it NULL
     COALESCE(x, 0)               = if x is NULL, use 0 instead
     CASE WHEN ... THEN ... END   = if / then / else inside a query
   ===================================================================== */


DROP TABLE IF EXISTS clean.maps, clean.player_stats, clean.team_agents;


/* ---------------------------------------------------------------------
   TABLE 1: clean.maps  (one row per map played)
   --------------------------------------------------------------------- */
CREATE TABLE clean.maps AS
SELECT
    -- Take the 4-digit year out of the tournament name: 'VCT 2025: EMEA Stage 1' -> 2025
    CAST(SUBSTRING(tournament FROM '20[0-9][0-9]') AS INT) AS season,
    tournament,
    stage,
    phase,
    match,
    map,

    -- FIX 4: NRG is called 'Mega Minors' in the source
    CASE WHEN team_a = 'Mega Minors' THEN 'NRG' ELSE team_a END AS team_a,
    CASE WHEN team_b = 'Mega Minors' THEN 'NRG' ELSE team_b END AS team_b,

    -- FIX 2: text -> whole numbers
    CAST(team_a_rounds  AS INT) AS team_a_rounds,
    CAST(team_b_rounds  AS INT) AS team_b_rounds,
    CAST(team_a_attack  AS INT) AS team_a_attack,
    CAST(team_a_defense AS INT) AS team_a_defense,
    CAST(team_b_attack  AS INT) AS team_b_attack,
    CAST(team_b_defense AS INT) AS team_b_defense,

    -- Overtime is empty when there was no overtime. Here empty really means 0.
    COALESCE(CAST(NULLIF(team_a_overtime, '') AS INT), 0) AS team_a_overtime,
    COALESCE(CAST(NULLIF(team_b_overtime, '') AS INT), 0) AS team_b_overtime,

    -- Who won the map? (the team with more rounds)
    CASE
        WHEN CAST(team_a_rounds AS INT) > CAST(team_b_rounds AS INT)
            THEN CASE WHEN team_a = 'Mega Minors' THEN 'NRG' ELSE team_a END
        ELSE CASE WHEN team_b = 'Mega Minors' THEN 'NRG' ELSE team_b END
    END AS winner

FROM raw.map_scores
WHERE stage <> 'Showmatch';   -- FIX 1 ( <> means "not equal to")


/* ---------------------------------------------------------------------
   TABLE 2: clean.player_stats  (one row per player per map)
   --------------------------------------------------------------------- */
CREATE TABLE clean.player_stats AS
SELECT
    CAST(SUBSTRING(tournament FROM '20[0-9][0-9]') AS INT) AS season,
    tournament,
    stage,
    phase,
    match,
    map,
    CASE WHEN team = 'Mega Minors' THEN 'NRG' ELSE team END AS team,   -- FIX 4
    player,
    LOWER(agent) AS agent,                                             -- FIX 7

    -- FIX 2 + FIX 3. Why CAST twice for whole numbers? Values look like '4.0'.
    -- Text '4.0' can't go straight to INT, so: text -> NUMERIC (4.0) -> INT (4).
    CAST(NULLIF(rating, '') AS NUMERIC)                     AS rating,
    CAST(CAST(NULLIF(combat_score, '') AS NUMERIC) AS INT)  AS combat_score,
    CAST(CAST(NULLIF(kills, '') AS NUMERIC) AS INT)         AS kills,
    CAST(CAST(NULLIF(deaths, '') AS NUMERIC) AS INT)        AS deaths,
    CAST(CAST(NULLIF(assists, '') AS NUMERIC) AS INT)       AS assists,
    CAST(NULLIF(REPLACE(kast, '%', ''), '') AS NUMERIC)     AS kast_pct,          -- '91%' -> 91
    CAST(CAST(NULLIF(damage_per_round, '') AS NUMERIC) AS INT) AS damage_per_round,
    CAST(NULLIF(REPLACE(headshot_pct, '%', ''), '') AS NUMERIC) AS headshot_pct,
    CAST(CAST(NULLIF(first_kills, '') AS NUMERIC) AS INT)   AS first_kills,
    CAST(CAST(NULLIF(first_deaths, '') AS NUMERIC) AS INT)  AS first_deaths

FROM raw.player_stats
WHERE side = 'both'            -- FIX 5
  AND map <> 'All Maps'        -- FIX 5
  AND stage <> 'Showmatch';    -- FIX 1


/* ---------------------------------------------------------------------
   TABLE 3: clean.team_agents  (one row per team per map per agent)
   FIX 6: the raw table has agent_1 ... agent_5 side by side.
   We SELECT once per agent column and stack the 5 results with UNION ALL.
   (UNION ALL = put results under each other and keep every row.)
   --------------------------------------------------------------------- */
CREATE TABLE clean.team_agents AS
WITH base AS (
    -- A CTE (WITH ... AS) is a named temporary result we can reuse below.
    SELECT
        CAST(SUBSTRING(tournament FROM '20[0-9][0-9]') AS INT) AS season,
        tournament, stage, phase, map,
        CASE WHEN team     = 'Mega Minors' THEN 'NRG' ELSE team     END AS team,      -- FIX 4
        CASE WHEN opponent = 'Mega Minors' THEN 'NRG' ELSE opponent END AS opponent,  -- FIX 4
        CASE WHEN result = 'win' THEN 1 ELSE 0 END AS won,   -- 1 = won, 0 = lost (makes win % easy)
        agent_1, agent_2, agent_3, agent_4, agent_5
    FROM raw.team_agents
    WHERE stage <> 'Showmatch'                                                         -- FIX 1
)
SELECT season, tournament, stage, phase, map, team, opponent, won, LOWER(agent_1) AS agent FROM base
UNION ALL
SELECT season, tournament, stage, phase, map, team, opponent, won, LOWER(agent_2) FROM base
UNION ALL
SELECT season, tournament, stage, phase, map, team, opponent, won, LOWER(agent_3) FROM base
UNION ALL
SELECT season, tournament, stage, phase, map, team, opponent, won, LOWER(agent_4) FROM base
UNION ALL
SELECT season, tournament, stage, phase, map, team, opponent, won, LOWER(agent_5) FROM base;


/* ---------------------------------------------------------------------
   CHECK: how many rows did we keep?
   Expected: maps 2860 | player_stats 28600 (= 2860 maps x 10 players) | team_agents 28520
   --------------------------------------------------------------------- */
SELECT 'maps' AS table_name, COUNT(*) AS rows_count FROM clean.maps
UNION ALL
SELECT 'player_stats', COUNT(*) FROM clean.player_stats
UNION ALL
SELECT 'team_agents',  COUNT(*) FROM clean.team_agents;


/* ---------------------------------------------------------------------
   CHECK 2: does every map's attack + defense + overtime add up to its score?
   Expected: 1 map (Team Liquid vs Karmine Corp on Split, VCT 2025 EMEA Stage 1).
   The source has no attack/defense numbers for that map (all zeros).
   File 5 skips it in the attack-vs-defense question.
   --------------------------------------------------------------------- */
SELECT tournament, match, map, team_a_rounds, team_a_attack, team_a_defense, team_b_rounds, team_b_attack, team_b_defense
FROM clean.maps
WHERE team_a_attack + team_a_defense + team_a_overtime <> team_a_rounds
   OR team_b_attack + team_b_defense + team_b_overtime <> team_b_rounds;
