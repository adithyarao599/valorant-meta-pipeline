# Valorant Pro Meta: What Actually Wins Maps? 🎯

SQL + Power BI analysis of professional Valorant: **VCT 2025–2026, 2,860 maps, 30 tournaments.**

## Questions and findings

| Question | Finding |
|---|---|
| Do maps favor attack or defense? | Every map is balanced (49.3%–51.3% attack round win rate). Bind leans most to attack. |
| Does the team with more first kills win? | Yes: **73.3%** of the time (1,825 of 2,489 maps with a first-kill leader). |
| Do the most-picked agents win the most? | No. Omen is in 64% of compositions but wins 49.7%; Chamber wins 55.6% at an 11% pick rate. |

## How it works

```
Kaggle CSVs ──▶ PostgreSQL: raw (as-is) ──▶ clean (7 data fixes) ──▶ star schema (SQL, and dbt) ──▶ SQL answers ──▶ Power BI
```

dbt builds the star schema as tested models (lineage graph below). The hand-built `star` schema and the dbt-built `dbt_star` schema hold the same rows; the comparison queries prove it.

![dbt lineage graph](docs/dbt_lineage.png)

| File | What it does |
|---|---|
| `sql/1_create_tables.sql` | creates the `raw` and `clean` schemas and the raw tables |
| `sql/2_load_data.sql` | loads the CSVs with psql `\copy` (local Postgres) |
| `sql/2_load_data_docker.sql` | same load, with paths that work inside the Docker container |
| `docker-compose.yml` | runs PostgreSQL 16 in Docker (port 5433) |
| `scripts/run_pipeline.ps1` | one command that runs the whole SQL pipeline in Docker |
| `scripts/load_data.py` | Python loader (pandas + SQLAlchemy) with row checks; alternative to the `\copy` step |
| `sql/3_check_data.sql` | row-count checks and first look at the data |
| `sql/4_clean_data.sql` | fixes 7 data-quality problems and builds the clean tables |
| `sql/5_answer_questions.sql` | warm-up queries and the 3 project questions |
| `sql/6_tables_for_powerbi.sql` | builds the first-kill table used by the dashboard |
| `sql/7_star_schema.sql` | star schema: 5 dimension tables + 3 fact tables (schema `star`) |
| `sql/8_window_queries.sql` | 5 window-function queries (RANK, LAG, running share, top-N per group, NTILE) |
| `valorant_dbt/` | dbt project: the star schema rebuilt as 8 tested models (schema `dbt_star`), 67 tests |
| `sql/9_compare_dbt_dims.sql`, `sql/10_compare_dbt_facts.sql` | prove the dbt tables hold the same rows as the hand-built `star` schema |

## Data quality highlights
- A team (NRG) was mislabeled as "Mega Minors" across every source file. Fixed in the clean layer.
- Player rows were stored 3 times (overall / attack / defense) plus "All Maps" totals. Filtered to avoid triple counting.
- The dataset's own pre-calculated attack/defense summary had sides **swapped on ~45% of maps**.
  Calculated from raw scores instead, and validated with a game rule (every first half is exactly 12 rounds).

Full details: [`docs/LEARNING_LOG.md`](docs/LEARNING_LOG.md) · Step-by-step explanation: [`docs/PROJECT_GUIDE.md`](docs/PROJECT_GUIDE.md)

## Run it yourself (Docker)
1. Install Docker Desktop.
2. Download the Kaggle dataset "Valorant Champion Tour 2021–2026 Data" (Ryan Luong) and put `vct_2025` and `vct_2026` in `data/`.
3. Copy `.env.example` to `.env` and set a password.
4. In PowerShell, from the project folder: `.\scripts\run_pipeline.ps1`
5. Connect pgAdmin or Power BI to `localhost`, port **5433**, database `valorant`.

The pipeline script also runs `dbt run` and `dbt test` at the end. One-time dbt setup: `pip install -r requirements.txt`, then create `~/.dbt/profiles.yml` with profile `valorant_dbt` (host `localhost`, port 5433, database `valorant`, schema `dbt_star`; see `docs/PROJECT_GUIDE.md` section 20). Skip dbt with `-SkipDbt`.

Optional: load the data with Python instead of `\copy`: `pip install -r requirements.txt`, then `.\scripts\run_pipeline.ps1 -PythonLoader`.

(Without Docker: create a PostgreSQL database and run the files in `sql/` in order, using `2_load_data.sql` in psql.)

## Roadmap
- [x] Phase 1: CSV → PostgreSQL → SQL analysis
- [x] Power BI dashboard (v1; redesign in progress)
- [x] Docker for the database
- [x] Python loader
- [x] Phase 1b: star schema and window functions
- [ ] Phase 2: Python + API ingestion
- [ ] Phase 3: AWS S3 data lake
- [x] dbt: star schema as tested models (67 tests)
- [ ] Phase 4: Snowflake
- [ ] Phase 5: automation (GitHub Actions)

## Data source
Kaggle dataset "Valorant Champion Tour 2021–2026 Data" by Ryan Luong, collected from [VLR.gg](https://www.vlr.gg).
Not affiliated with Riot Games or VLR.gg.
