-- Compare each dbt dimension with its hand-built twin. Every differing_rows must be 0.
SELECT 'dim_tournament' AS tbl,
       (SELECT count(*) FROM dbt_star.dim_tournament) AS dbt_rows,
       (SELECT count(*) FROM star.dim_tournament)     AS hand_rows,
       (SELECT count(*) FROM (SELECT * FROM dbt_star.dim_tournament EXCEPT SELECT * FROM star.dim_tournament) x) AS differing_rows
UNION ALL
SELECT 'dim_match',
       (SELECT count(*) FROM dbt_star.dim_match),
       (SELECT count(*) FROM star.dim_match),
       (SELECT count(*) FROM (SELECT * FROM dbt_star.dim_match EXCEPT SELECT * FROM star.dim_match) x)
UNION ALL
SELECT 'dim_team',
       (SELECT count(*) FROM dbt_star.dim_team),
       (SELECT count(*) FROM star.dim_team),
       (SELECT count(*) FROM (SELECT * FROM dbt_star.dim_team EXCEPT SELECT * FROM star.dim_team) x)
UNION ALL
SELECT 'dim_agent',
       (SELECT count(*) FROM dbt_star.dim_agent),
       (SELECT count(*) FROM star.dim_agent),
       (SELECT count(*) FROM (SELECT * FROM dbt_star.dim_agent EXCEPT SELECT * FROM star.dim_agent) x);
