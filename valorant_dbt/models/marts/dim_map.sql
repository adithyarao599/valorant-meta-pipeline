{{ config(materialized='table') }}

-- One row per Valorant map. Same logic as the dim_map INSERT in sql/7_star_schema.sql,
-- but dbt creates the table for us and we can test it.
select
    row_number() over (order by map) as map_key,   -- surrogate key (1, 2, 3...)
    map                              as map_name
from (
    select distinct map
    from {{ source('clean', 'maps') }}
) m
