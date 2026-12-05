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
Kaggle CSVs ──▶ PostgreSQL: raw (as-is) ──▶ clean (7 data fixes) ──▶ SQL answers ──▶ Power BI
```

| File | What it does |
|---|---|
| `sql/1_create_tables.sql` | creates the `raw` and `clean` schemas and the raw tables |
| `sql/2_load_data.sql` | loads the CSVs with psql `\copy` |
| `sql/3_check_data.sql` | row-count checks and first look at the data |
| `sql/4_clean_data.sql` | fixes 7 data-quality problems and builds the clean tables |
| `sql/5_answer_questions.sql` | warm-up queries and the 3 project questions |

## Data quality highlights
- A team (NRG) was mislabeled as "Mega Minors" across every source file. Fixed in the clean layer.
- Player rows were stored 3 times (overall / attack / defense) plus "All Maps" totals. Filtered to avoid triple counting.
- The dataset's own pre-calculated attack/defense summary had sides **swapped on ~45% of maps**.
  Calculated from raw scores instead, and validated with a game rule (every first half is exactly 12 rounds).

Full details: [`docs/LEARNING_LOG.md`](docs/LEARNING_LOG.md) · Step-by-step explanation: [`docs/PROJECT_GUIDE.md`](docs/PROJECT_GUIDE.md)

## Run it yourself
1. Download the Kaggle dataset "Valorant Champion Tour 2021–2026 Data" (Ryan Luong) and put `vct_2025` and `vct_2026` in `data/`.
2. Create a PostgreSQL database, then run the files in `sql/` in order (file 2 in psql).

## Roadmap
- [x] Phase 1: CSV → PostgreSQL → SQL analysis
- [ ] Power BI dashboard
- [ ] Phase 1b: star schema and window functions
- [ ] Phase 2: Python + API ingestion
- [ ] Phase 3: AWS S3 data lake
- [ ] Phase 4: Snowflake + dbt
- [ ] Phase 5: automation (GitHub Actions)

## Data source
Kaggle dataset "Valorant Champion Tour 2021–2026 Data" by Ryan Luong, collected from [VLR.gg](https://www.vlr.gg).
Not affiliated with Riot Games or VLR.gg.
