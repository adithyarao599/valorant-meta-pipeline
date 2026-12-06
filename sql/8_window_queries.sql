/* =====================================================================
   FILE 8: WINDOW FUNCTIONS  (all queries run on the star schema)
   Where to run: pgAdmin (run one query at a time: select it, press F5), or psql -f.

   WHAT IS A WINDOW FUNCTION?
     GROUP BY squashes many rows into one row per group, and the detail is gone.
     A window function does a calculation ACROSS related rows but KEEPS every row.
     Think: "for each row, look at the other rows in its group/order, and add a column with what you found."

     function(...) OVER (PARTITION BY a ORDER BY b)
        PARTITION BY a = restart the calculation for each value of a   (like GROUP BY, without squashing)
        ORDER BY b     = the order inside the group (needed for ranks, LAG, running totals)
        OVER ()        = no partition: the window is the whole result

   WHY NOT only GROUP BY and joins? Rankings, "compared to the previous season", "share of the total" and
   "running total" are painful or impossible without windows. They're asked about in most SQL interviews.

   Window functions run AFTER WHERE / GROUP BY / HAVING. So you can't filter on a window result in the same
   query's WHERE. Wrap the query in a CTE or subquery, then filter outside (W1 and W4 do this).
   ===================================================================== */


/* ---------------------------------------------------------------------
   W1. RANK: top 5 teams by map win rate, per season (min. 25 maps)
   RANK()        ties share a rank and the next rank is skipped:  1, 2, 2, 4
   DENSE_RANK()  ties share a rank, nothing skipped:              1, 2, 2, 3
   ROW_NUMBER()  always unique, ties broken arbitrarily:          1, 2, 3, 4
   --------------------------------------------------------------------- */
WITH team_season AS (
    SELECT dt.season, tm.team_name,
           COUNT(*)                     AS maps_played,
           SUM(f.won)                   AS maps_won,
           ROUND(100.0 * AVG(f.won), 1) AS win_pct
    FROM star.fact_map_result f
    JOIN star.dim_match dm      ON dm.match_key = f.match_key
    JOIN star.dim_tournament dt ON dt.tournament_key = dm.tournament_key
    JOIN star.dim_team tm       ON tm.team_key = f.team_key
    GROUP BY dt.season, tm.team_name
    HAVING COUNT(*) >= 25                          -- small samples jump around
),
ranked AS (
    SELECT *, RANK() OVER (PARTITION BY season ORDER BY win_pct DESC) AS season_rank
    FROM team_season
)
SELECT season, season_rank, team_name, maps_played, maps_won, win_pct
FROM ranked
WHERE season_rank <= 5
ORDER BY season, season_rank, team_name;


/* ---------------------------------------------------------------------
   W2. LAG: how did each map's attack win % change from 2025 to 2026?
   LAG(x) = the value of x from the PREVIOUS row in the window (here: the previous season of the same map).
   The first row of each partition has no previous row, so LAG gives NULL.
   This reproduces the "biggest moves" table in Power BI (Corrode -4.2 ... Sunset +2.0).
   --------------------------------------------------------------------- */
WITH map_season AS (
    SELECT dmap.map_name, dt.season,
           ROUND(100.0 * SUM(f.attack_rounds_won) / SUM(f.attack_rounds_won + f.defense_rounds_won), 1) AS attack_pct
    FROM star.fact_map_result f
    JOIN star.dim_map dmap      ON dmap.map_key = f.map_key
    JOIN star.dim_match dm      ON dm.match_key = f.match_key
    JOIN star.dim_tournament dt ON dt.tournament_key = dm.tournament_key
    GROUP BY dmap.map_name, dt.season
),
with_prev AS (
    SELECT map_name, season, attack_pct,
           LAG(attack_pct) OVER (PARTITION BY map_name ORDER BY season) AS prev_season_pct
    FROM map_season
)
SELECT map_name, prev_season_pct AS pct_2025, attack_pct AS pct_2026,
       ROUND(attack_pct - prev_season_pct, 1) AS change_pts
FROM with_prev
WHERE prev_season_pct IS NOT NULL                  -- drops maps that exist in only one season
ORDER BY change_pts;


/* ---------------------------------------------------------------------
   W3. SUM() OVER: each agent's share of all picks, and the running (cumulative) share
   SUM(picks) OVER ()                      = grand total, repeated on every row
   SUM(picks) OVER (ORDER BY picks DESC)   = running total from the top down
   Answers: "how many agents make up half of all picks?"
   (agent_name is a tie-breaker so agents with equal picks get a stable order.)
   --------------------------------------------------------------------- */
WITH agent_picks AS (
    SELECT ag.agent_name, COUNT(*) AS picks
    FROM star.fact_agent_pick f
    JOIN star.dim_agent ag ON ag.agent_key = f.agent_key
    GROUP BY ag.agent_name
)
SELECT agent_name, picks,
       ROUND(100.0 * picks / SUM(picks) OVER (), 1)                                         AS share_pct,
       ROUND(100.0 * SUM(picks) OVER (ORDER BY picks DESC, agent_name) / SUM(picks) OVER (), 1) AS cumulative_pct
FROM agent_picks
ORDER BY picks DESC, agent_name;


/* ---------------------------------------------------------------------
   W4. ROW_NUMBER: the 3 most-picked agents on each map, with pick rate and win rate
   Pick rate = picks / team-maps on that map. Each team-map has 5 agents, so team-maps = total picks on the map / 5.
   "Top N per group" is the classic ROW_NUMBER() question: number the rows inside each group, keep numbers <= N.
   --------------------------------------------------------------------- */
WITH agent_map AS (
    SELECT dmap.map_name, ag.agent_name,
           COUNT(*)                     AS picks,
           ROUND(100.0 * AVG(f.won), 1) AS win_pct
    FROM star.fact_agent_pick f
    JOIN star.dim_map dmap ON dmap.map_key = f.map_key
    JOIN star.dim_agent ag ON ag.agent_key = f.agent_key
    GROUP BY dmap.map_name, ag.agent_name
),
numbered AS (
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY map_name ORDER BY picks DESC, agent_name) AS pick_order,
           ROUND(100.0 * picks / (SUM(picks) OVER (PARTITION BY map_name) / 5.0), 1)  AS pick_rate_pct
    FROM agent_map
)
SELECT map_name, pick_order, agent_name, picks, pick_rate_pct, win_pct
FROM numbered
WHERE pick_order <= 3
ORDER BY map_name, pick_order;


/* ---------------------------------------------------------------------
   W5. NTILE: split the 2026 teams into 4 tiers by win rate
   NTILE(4) sorts the rows and cuts them into 4 equal-sized groups (1 = best quarter).
   Handy for "top quartile / bottom quartile" without choosing cut-off numbers by hand.
   --------------------------------------------------------------------- */
WITH team_2026 AS (
    SELECT tm.team_name,
           COUNT(*)                     AS maps_played,
           ROUND(100.0 * AVG(f.won), 1) AS win_pct
    FROM star.fact_map_result f
    JOIN star.dim_match dm      ON dm.match_key = f.match_key
    JOIN star.dim_tournament dt ON dt.tournament_key = dm.tournament_key
    JOIN star.dim_team tm       ON tm.team_key = f.team_key
    WHERE dt.season = 2026
    GROUP BY tm.team_name
    HAVING COUNT(*) >= 25
)
SELECT NTILE(4) OVER (ORDER BY win_pct DESC) AS tier, team_name, maps_played, win_pct
FROM team_2026
ORDER BY win_pct DESC, team_name;

/* NOTE: "form over time" (a team's running win rate across the season) is NOT possible here.
   The dataset has no match dates, and the row order in the files is not a reliable timeline.
   Be upfront about that in an interview: it's a data limit, not a SQL limit. */
