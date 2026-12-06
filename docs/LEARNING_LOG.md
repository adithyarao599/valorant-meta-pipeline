# Learning Log

Everything that happened in this project, in order: **decisions** (why we chose something),
**issues** (what went wrong and how it was fixed) and **data-quality problems** found in the data.
Re-read this before interviews. Most good interview stories are in here.

Legend: 🧭 Decision · 🐞 Issue · 🔧 Change · 🔍 Data-quality finding

---

## Friday, 4 Dec 2026: choosing the project

### 🧭 D1. Topic: Valorant pro esports
- **Options considered:** F1 tyre strategy, Valorant meta, K-pop music video tracker, building energy anomalies, F1 Fantasy optimizer.
- **Chosen:** Valorant. It's a topic I enjoy, the data is rich, and the questions map to classic analyst questions.
- **Lesson:** pick a topic you care about. You'll explain it many times in interviews.

### 🧭 D2. Wanted tools: SQL, API, Power BI, Snowflake, cloud, data lake
- **Plan at first:** pull data from an API into a cloud data lake, then into Snowflake, then into Power BI.
- **Problem found:** Riot's official VALORANT API gives **no personal developer keys**, only approved production apps.
- **Workaround planned:** an unofficial API (vlrggapi, which reads VLR.gg). Kept for phase 2.

### 🔧 C1. Cloud choice changed: Azure → AWS
- **Why the first pick was wrong:** it assumed I use Azure at work. I don't (Azure DevOps there is only for tickets), and I don't use Amazon EKS either.
- **Decision:** AWS S3 for the future data-lake phase. It's in more job postings, and Amazon is a FAANG company.
- **Lesson:** state your real experience clearly. Plans built on wrong assumptions waste time.

### 🧭 D3. Scope cut: one technology at a time
- **Why:** I've only used SQL and Power BI before. Learning 6 tools in one weekend means understanding none of them.
- **Decision:** Phase 1 = CSV → PostgreSQL → Power BI. Add API, cloud, Snowflake and automation one phase at a time.
- **Result:** the API was swapped for a Kaggle CSV dataset in phase 1.

---

## Saturday, 5 Dec 2026: data and database

### 🧭 D4. Dataset: Kaggle "Valorant Champion Tour 2021–2026 Data"
- 6 seasons, 22 CSV files per season, collected from VLR.gg.
- **Seasons kept:** 2025 and 2026, the two most recent complete seasons. 2026 includes Champions in October, so it's finished.
- **Files kept:** 3 of 22 per season (see PROJECT_GUIDE section 4 for why).

### 🐞 I1. Unneeded files couldn't be deleted automatically
- **What happened:** the tool for running commands on my laptop failed to start.
- **Fix:** a PowerShell script to clean the folder myself.
- **Lesson:** deleting is permanent (no Recycle Bin from scripts), so a list of what will be deleted is worth reading first.

### 🔧 C2. Folder renamed and reorganized
- `D:\Data_Project\archive (2)` → `D:\Data_Project\Valorant`, with `data/`, `sql/`, `powerbi/` inside.
- **Knock-on effect:** every file path in the load script had to change.
- **Lesson:** decide the folder structure *before* writing scripts with full paths in them.

### 🐞 I2. Load error: `relation "raw.maps_scores" does not exist`
- **What happened:** the load file ran in psql, connected to the database **Valorant**, but the tables had been
  created earlier in pgAdmin while connected to a **different database** (the default `postgres`).
- **How it was spotted:** the psql prompt showed `Valorant=#`, so the tables had to exist in *that* database.
- **Fix:** ran every script in the same psql session, so they all hit the same database.
- **Lesson:** always check which database you're connected to. In pgAdmin, look at the top of the Query Tool.
  Anywhere, `SELECT current_database();` tells you.

### 🔧 C3. Version 1 was too complex → rebuilt as version 2 (simple)
**Version 1 had:** 8 raw tables, 3 layers (raw / staging / marts), a star schema with 9 fact and dimension tables,
and analysis queries with window functions, `FILTER`, `LATERAL` and self-joins.
**Problem:** for a first SQL project, I couldn't explain most of it. A project you can't explain hurts in an interview.

**Version 2 changes:**

| What | Version 1 | Version 2 | Why |
|---|---|---|---|
| SQL files | `01_schemas` … `07_analysis` (7 files) | `1_create_tables` … `5_answer_questions` (5 files) | names say what each file does |
| Schemas | raw, staging, marts | raw, clean | two layers are enough to learn the idea |
| Raw tables | 8 | 3 | only what the 3 questions need |
| Clean objects | 5 views + 9 star-schema tables | 3 tables | easy to picture: "the clean data is saved here" |
| Hardest SQL | window functions, LATERAL, FILTER | CTE, JOIN, CASE, UNION ALL | learn the foundations first |
| Comments | short | every step explained | for learning and revision |

**Columns renamed (raw → simpler):**

| CSV column | Old table column | New column |
|---|---|---|
| Match Type | match_type | `phase` |
| Match Name | match_name | `match` |
| Team A Score | team_a_score | `team_a_rounds` |
| Team A Attacker Score | team_a_attacker_score | `team_a_attack` |
| Team A Defender Score | team_a_defender_score | `team_a_defense` |
| Team A Overtime Score | team_a_overtime_score | `team_a_overtime` |
| Average Combat Score | acs | `combat_score` |
| Kills - Deaths (KD) | kd_diff | `kill_diff` |
| Kill, Assist, Trade, Survive % | kast_pct | `kast` (raw) / `kast_pct` (clean) |
| Average Damage Per Round | adr | `damage_per_round` |
| Kills - Deaths (FKD) | fk_fd_diff | `first_kill_diff` |
| Agents | agents | `agent` |

**Tables renamed:** `maps_scores` → `map_scores`, `player_map_overview` → `player_stats`, `team_agent_comps` → `team_agents`.
**Kept for later:** the star schema returns in phase 1b, once the basics are solid.

---

## Saturday, 5 Dec 2026 (evening): tools and GitHub

### 🐞 I3. "Which tool do I run the SQL in? VS Code or SQL Server Management Studio?"
- **Answer:** neither. **pgAdmin** for normal SQL, **psql** for the `\copy` load file.
- **Why not SSMS:** it only works with Microsoft SQL Server, a different database product. It can't connect to PostgreSQL.
- **Why not VS Code (for SQL):** it can run SQL with an extension, but that's extra setup. VS Code is used for Git instead.
- **Lesson:** every database has its own client tools. Learn which tool goes with which database.

### 🐞 I4. `fatal: not a git repository`
- **What happened:** ran `git remote add` in `C:\Users\user` (the home folder), not in the project folder, and before `git init`.
- **How it was spotted:** the terminal prompt showed `PS C:\Users\user>`.
- **Fix:** `cd "D:\Data_Project\Valorant"`, then `git init` and the rest of the steps.
- **Lesson:** always check the folder in the prompt before running Git. In VS Code, open the project folder first,
  so the terminal starts inside it.

### 🔎 Note: `LF will be replaced by CRLF` warnings
- Not an error. Windows ends lines with CRLF and Linux/Mac with LF; Git converts automatically.

### 🐞 I5. `Password authentication is not supported for Git operations`
- **What happened:** the push used a password. GitHub stopped accepting account passwords for Git in 2021.
- **Fix:** removed the old GitHub entry in Windows Credential Manager, ran `git config --global credential.helper manager`,
  pushed again, and signed in through the browser pop-up. (Backup option: a personal access token pasted as the password.)
- **Lesson:** Git logins today go through the browser or a token, never your GitHub password.

### 🐞 I6. `remote: Repository not found`
- **What happened:** the sign-in worked, but the repo `valorant-meta-pipeline` hadn't been created on GitHub yet
  (or the name didn't match exactly).
- **Fix:** created the repo on GitHub with the exact name and **no** README/.gitignore/license ticked, then pushed again.
- **Lesson:** `git push` uploads to a repo that must already exist. Names must match exactly. `git remote -v` shows the address Git uses.

### 🐞 I7. Commit landed on `master`, not `main`
- **What happened:** all commands were pasted together, so `git branch -M main` ran *after* the first commit.
- **Effect:** none. The branch was renamed to `main` before the push.
- **Lesson:** run Git commands one at a time while learning, and read each output.

### ✅ Milestone: project is on GitHub
- github.com/adithyarao599/valorant-meta-pipeline. First commit: 9 files (SQL, docs, README, .gitignore). No data files uploaded.

### 🐞 I8. Power BI table names: `clean_maps`, not `maps`
- **What happened:** the guide's DAX used `maps[...]`, but Power BI named the imported table after the schema + table (`clean_maps`).
- **Fix:** renamed the 4 tables in Power BI to `maps`, `player_stats`, `team_agents` and `map_first_kills`
  (Data pane → double-click the table name). Shorter names = shorter, more readable DAX.
- **Lesson:** Power BI adds the schema to table names on import. Rename tables right after loading,
  *before* writing measures, because renaming later can break visuals.

### 🐞 I9. Page 1 showed only 11 maps (2025 only)
- **What happened:** Breeze and Summit were missing, and Bind showed ~52% instead of 51.3%.
- **How it was spotted:** Breeze and Summit were only played in 2026, and 52.0% is Bind's 2025 value. Comparing with the SQL result exposed it.
- **Cause:** the season slicer had 2025 selected.
- **Fix:** unselected the tile. **In Power BI, nothing selected in a slicer = everything included.**
- **Lesson:** always check dashboard numbers against your SQL answers. If they differ, look for a hidden filter.

### 🐞 I10. Axis showed 0.0–0.5 and all bars looked the same length
- **Fix 1:** formatted the measure as % (Measure tools → %, 1 decimal).
- **Fix 2:** zoomed the X-axis to 45%–55%, so differences of 1–2 points are visible.
- **Lesson:** a zoomed axis is fine, but say so when presenting. Hiding it would mislead.

### 🐞 I11. Red/blue bar colors via "Rules" didn't work
- **Fix:** a color measure instead: `Attack Bar Color = IF([Attack Win %] >= 0.5, "#E8553E", "#3B7DDD")`,
  then Bars → Colors → fx → Format style **Field value** → `Attack Bar Color`.
- **Why this way is better:** the rule lives in one visible formula, and it can be reused on other visuals.
- **Note:** fx is greyed out when the chart has a Legend field.

### ✅ Milestone: dashboard page 1 (Attack vs Defense) done
- 13 maps, Bind 51.3% (most attack-sided) → Haven/Ascent/Sunset 49.3%. Matches SQL Q1 exactly.

### ✅ Milestone: dashboard v1 committed
- Commit `Dashboard v1: pages 1 and 2 (basic layout)` pushed to `main`, so GitHub keeps the "before" version of the dashboard.

## Saturday, 5 Dec 2026 (night): making the dashboard professional

### 🧭 D5. Redesign instead of adding more charts
- **Problem:** pages 1 and 2 worked but "looked like a trial run" next to professional dashboards.
- **Decision:** first saw 2 mockups (one per page) built with the real numbers, then rebuilt page by page.
- **What changes:** a theme file, a header, a page navigator, a KPI row, one main chart per page, a key-insight box and footnotes.
- **Why not more visuals:** professional dashboards have 2–3 visuals per page, each answering one question. More charts = more noise.
- **Page 2 plan:** the donut becomes a single stacked bar (people compare bar lengths more accurately than slices of a circle),
  and the column chart gets a 50% reference line.

### 🔧 C4. Theme file added: `powerbi/valorant_theme.json`
- Imported with View → Themes → Browse for themes.
- **Why:** colors, fonts, card borders and page background set once, for every page, and versioned in Git.
- Same colors as before: attack `#E8553E`, defense `#3B7DDD`.

### 🔧 C5. Page 1 chart changed: zoomed axis → "difference from 50%"
- **Before:** Attack Win % on an axis zoomed to 45–55% (see I10).
- **After:** new measure `Diff vs 50% = [Attack Win %] - 0.5` → a diverging bar chart centered on 0.
- **Why:** no hidden axis zoom to explain. Left = defense-sided, right = attack-sided, and the bar length *is* the imbalance.

### 🔧 C6. Page 1 gets a 2025 → 2026 change table
- Measures `Attack Win % 2025/2026` use `CALCULATE(..., maps[season] = 2025)`, which overrides the slicer,
  so the table shows both seasons whatever the slicer says.
- Maps played in only one season (Breeze, Summit, Icebox) have a blank change and are filtered out.
- **Finding:** Corrode moved 4.2 pts towards defense (51.8% → 47.6%), the biggest shift. Haven and Sunset moved ~2 pts towards attack.

### 🔎 Note: why "Top Attack Map" needs TOPN
A card shows one value, but "which map has the highest %" is a question about a list.
`ADDCOLUMNS(VALUES(maps[map]), ...)` builds the list, `TOPN(1, ...)` keeps the winner, `MAXX` returns its name.
The "most defense-sided" card was skipped on purpose: Haven, Ascent and Sunset tie at 49.3%, and a card would show only one of them.

### 🐞 I12. Theme file "didn't work"
- **What happened:** after importing `valorant_theme.json` the page didn't look like the mockup, so a dark background was set by hand instead.
- **Likely causes:** (1) the first theme was a *light* theme, while the mockup is dark; (2) a theme never overrides formatting
  already set by hand on a visual. You have to use **Reset to default** in the Format pane to let the theme take over.
- **Change:** added `powerbi/valorant_theme_dark.json` with the mockup's colors (page `#1A1A1A`, cards `#262626`, text `#F2F2F2`).
- **Lesson:** apply the theme *first*, then build visuals. If an import shows an error, the message names the bad property.

### 🐞 I13. KPI cards showed no numbers (only the overtime one did)
- **Cause 1:** the card values were there but **dark text on a dark background** (Power BI's default callout color is near-black).
  The titles were visible only because they had been colored white by hand.
- **Cause 2:** the "Overtime Maps %" visual was a **column chart**, not a card, so it showed a bar instead of a number.
- **Fix:** Format → Callout value → font color `#F2F2F2` (or the dark theme, which sets it for every card),
  and change the overtime visual's type to Card (new).
- **Lesson:** when a visual looks empty, first check whether it's a color problem: hover over it (the tooltip shows the value)
  or select it and look at the Format pane.

### 🔧 C7. Page 1 rebuilt to match the dark mockup exactly
- KPIs changed to: Maps analysed (2,859) · Most attack-sided (51.3%, Bind) · Most defense-sided (49.3%, Ascent/Haven/Sunset) · Spread (2.0 pts).
  The overtime KPI was dropped to match the mockup.
- `Maps Analysed` excludes the map with no side data, so the card and the footnote agree (2,859, not 2,860).
- New measures `Most Defense Maps` (CONCATENATEX, so the 3-way tie shows every map), `Spread Pts`, `Move Text`, `Abs Change` and reference-label texts.
- Biggest-moves table uses a **Top N = 5 by Abs Change** filter.
- Colors updated to the mockup's orange `#E07B39` and blue `#5B78E5`.
- Full steps are in PROJECT_GUIDE section 15.

## Sunday, 6 Dec 2026: next phase, Docker

### 🧭 D6. Only learn tools I can defend in an interview
- **Rule I set:** a tool goes on the resume only if I can explain it and rebuild a small version of it without notes.
- **Plan:** Docker (light) → Python loader → star schema + window functions are the core.
  dbt is a stretch, only after star schema is solid. GitHub Actions and AWS/Snowflake are skipped for now.
- **Why:** it is easy to have AI generate ten tools and be unable to explain three. Fewer tools, each understood, is more convincing.
- **Habit:** read all generated code, retype the key part from memory, and answer the "explain it back" questions in the guide.

### 🔧 C8. Database now runs in Docker (PostgreSQL 16, port 5433)
- **Added:** `docker-compose.yml`, `.env.example`, `sql/2_load_data_docker.sql`, `scripts/run_pipeline.ps1`. `.env` added to `.gitignore`.
- **Why Docker:** anyone can rebuild the database from the repo with one command. See PROJECT_GUIDE section 16.
- **Why port 5433:** Windows Postgres already uses 5432.
- **Why a separate load file:** `\copy` reads paths from where psql runs. Inside the container, the project data is at `/data`, not `D:/...`.
- **Original files unchanged:** the local (non-Docker) way still works.
- **Tested before delivery:** the SQL files were run end to end on real data with container-style paths, and every count matched
  (raw 2865 / 119421 / 5704, clean 2860 / 28600 / 28520 / 2724).
  The Docker setup itself was not run, because Docker is not available where it was written. Expect to fix small setup issues and log them below.

### 🔎 Things that commonly go wrong with Docker on Windows (check here first)
| Symptom | Likely cause and fix |
|---|---|
| `docker: command not found` / daemon error | Docker Desktop isn't running. Start it and wait for "Engine running". |
| WSL 2 error on first start | Docker Desktop needs WSL 2. Run `wsl --install` in an admin PowerShell, then restart. |
| `port is already allocated` | Something uses 5433. Change `POSTGRES_PORT` in `.env`. |
| `/data/...: No such file or directory` | The `data/` folder isn't in the project folder, or Docker can't see drive D:. Docker Desktop → Settings → Resources → File sharing. |
| Script blocked: "running scripts is disabled" | PowerShell policy. Run `Set-ExecutionPolicy -Scope Process Bypass`, then the script. |
| Password change in `.env` has no effect | The database was created with the old password. `docker compose down -v` and start again (this wipes the data). |
| `.env` missing | `Copy-Item .env.example .env`, then edit. |

### ✅ Milestone: Docker pipeline ran clean on the first try
- `run_pipeline.ps1` pulled postgres:16, created the volume and ran files 1, 2 (docker), 3, 4 and 6 with no errors.
- Every count matched: raw 2865 / 119421 / 5704, clean 2860 / 28600 / 28520 / 2724, first-kill outcomes 1825 / 664 / 235.

### 🧭 D7. When to commit
- Commit after each **complete, working unit** (a finished step, or one fixed issue), with a message that says what it does.
  `commit` saves locally, `push` sends to GitHub. Check `git status` first so no `.env`, data or passwords go in.

### 🔧 C9. Python loader added (`scripts/load_data.py`, `requirements.txt`)
- **What:** pandas + SQLAlchemy + psycopg2 + python-dotenv load the 6 CSVs into the raw tables, in one transaction, with a rows-read vs rows-loaded check.
- **Why:** first Python step; gives checks and clear errors, and the same pattern is reused by later phases.
- **Why not replace `\copy`:** `\copy` is faster (~3 s vs ~45 s) and simpler for 120k rows, so both are kept. See PROJECT_GUIDE section 17.
- **Design choices:** `dtype=str` (no type guessing: the clean layer does the typing), rename by column position (CSV headers are the original hard names),
  `''` → NULL like `\copy`, column names read from the database, settings from `.env`.
- **`run_pipeline.ps1`** got a `-PythonLoader` switch that swaps step 2 for the Python script.
- **Tested before delivery** on the real data: counts correct, an md5 fingerprint of every row in all 3 tables was **identical** to the `\copy` load,
  and a missing file rolled the load back leaving the tables unchanged. Not run yet on Windows, so expect small setup issues; log them below.

### 🔎 Things that commonly go wrong with the Python setup on Windows
| Symptom | Likely cause and fix |
|---|---|
| `python` not recognized | Python isn't on PATH. Reinstall and tick "Add python.exe to PATH", or try `py` instead of `python`. |
| `Activate.ps1 cannot be loaded` | `Set-ExecutionPolicy -Scope Process Bypass`, then activate again. |
| `ModuleNotFoundError: No module named 'pandas'` | The venv isn't active (no `(.venv)` in the prompt), or `pip install -r requirements.txt` wasn't run. |
| `psycopg2.OperationalError: connection refused` | The container isn't running (`docker compose up -d`), or the port in `.env` is wrong (5433). |
| `password authentication failed` | The password in `.env` differs from the one the database was created with. `docker compose down -v` and start again (wipes data). |
| `Missing setting POSTGRES_USER` | There's no `.env` in the project folder. `Copy-Item .env.example .env`. |
| `relation "raw.map_scores" does not exist` | Run `1_create_tables.sql` first (the pipeline script does it). |

## Sunday, 6 Dec 2026 (afternoon): star schema and window functions

### 🧭 D8. Star schema design: two facts, five dimensions, grain decided first
- **Facts:** `fact_map_result` (one row per team per map, 2 rows per map, 5,720) and `fact_agent_pick` (one row per agent pick, 28,520).
- **Dimensions:** tournament (holds the season), match, map, team, agent. No player table yet; no separate season table.
- **Why the grain is "team per map" and not "map":** the question "attack win %" and "which team won" both read naturally from the team's view,
  and a map's two rows can be put back together with `map_played_id`.
- **Why `fact_agent_pick` carries dimension keys, not a link to `fact_map_result`:** standard star design: facts talk to dimensions, not to each other.
- **Why a new schema called `star`, not `marts`:** `marts` was the version 1 name that file 1 still drops. A different name avoids confusion.

### 🔧 C10. Added `sql/7_star_schema.sql` and `sql/8_window_queries.sql`
- File 7 builds and loads the 7 tables with primary keys, foreign keys, `UNIQUE` and `CHECK` rules, then checks counts and reconciles Q1.
- File 8 has 5 window queries: RANK, LAG, running share, top-N per group (ROW_NUMBER), NTILE.
- `run_pipeline.ps1` now also runs file 7. README and the guide (section 18) updated.
- **Tested on the real data before delivery:** dimensions 30 / 1,120 / 13 / 67 / 29, facts 5,720 / 28,520, and every foreign key accepted.
  Attack win % per map from the star schema equals the earlier answer (Bind 51.3 ... Haven 49.3), the LAG query reproduces the Power BI table
  (Corrode -4.2 ... Sunset +2.0), and Omen's 3,660 picks match Q3.

### 🔎 Finding: two source files agree with each other
- Joining `team_agents` to `maps` matched all 5,704 team-maps exactly once, and the win/loss flag agreed with the map winner every time.
- Useful to say in an interview: it's an independent consistency check between two files from the same source.

### 🔎 Finding: why there is no "form over time" query
- The dataset has no match dates. The row order in the CSVs looks newest-first but isn't something to rely on.
  A "running win rate" would be a guess, so the running calculation in W3 uses cumulative *share* instead, which needs no timeline.

### 🔎 Things that may go wrong with these files
| Symptom | Likely cause and fix |
|---|---|
| `schema "clean" does not exist` / `relation clean.maps does not exist` | File 7 reads the clean tables. Run file 4 first (the pipeline does). |
| `violates foreign key constraint` during load | A name in a fact table has no row in a dimension. Check the dimension `INSERT` covers every source of that name. |
| `duplicate key value violates unique constraint` | The same combination appears twice. Check the join isn't multiplying rows (compare counts before and after the join). |
| Window query returns an error about `WHERE` | You filtered on a window result in the same query. Wrap it in a CTE and filter outside. |
| Different row counts from the expected values | Stop and investigate before continuing. A changed count means a changed join. |

### 🐞 I14. `relation "star.fact_map_result" does not exist` in pgAdmin
- **What happened:** running window query W1 in pgAdmin failed with SQLSTATE 42P01 (undefined table).
- **What it means:** the query is fine; the database it ran against has no `star` schema. Two ways that happens:
  1. pgAdmin is connected to a **different server/database** than the Docker one (same family as I2). The Docker database is `localhost`, **port 5433**;
     the old Windows Postgres is port 5432 and never got the star schema.
  2. Connected to the right database, but **file 7 hasn't been run there yet** (for example the pipeline was run before file 7 existed).
- **How to tell which (run in the Query Tool):**
  `SELECT schema_name FROM information_schema.schemata ORDER BY 1;`
  - sees `raw` and `clean` but no `star` → cause 2, run file 7.
  - sees no `raw`/`clean` either → cause 1, wrong server. Use the server registered with port 5433.
  (A check by port number won't work: `inet_server_port()` shows 5432 even for Docker, because that is the port *inside* the container.)
- **Lesson:** when "relation does not exist", check *where* you're connected before suspecting the SQL.
  Look at the server name in pgAdmin's left tree, and list the schemas.

### 🔧 C11. File 7 no longer contains `\set ON_ERROR_STOP on`
- **Why:** `\set` is a psql-only command. The file's header said it could run in pgAdmin, but pgAdmin would stop with a syntax error on that line. That was my mistake.
- **Change:** removed the line. When using psql, pass `-v ON_ERROR_STOP=1` (the pipeline script already does). The header now says so.
- **Rule of thumb:** a line starting with a backslash is psql-only. Files 2 and 2_docker use `\copy` and `\set`, so they must be run in psql.

## Sunday, 6 Dec 2026 (evening): Power BI on the star schema

### 🧭 D9. Rebuild the Power BI model on the star schema
- **Why:** version 1 had 4 unrelated tables, one season slicer per page and measures tied to table quirks (`team_a`/`team_b`).
  On a star schema one slicer drives every page, and the model matches what dbt/Snowflake use.
- **Approach:** migrate the existing report in place (backup first; v1 is also in Git history) instead of starting a new file,
  so the layout work is kept. Steps are in PROJECT_GUIDE section 19.
- **Not changed:** the visual design, the colors, the measures that only read other measures.

### 🔧 C12. Third fact table: `star.fact_first_kills`
- **Why:** page 2 (first kills) came from `clean.map_first_kills`, which can't be related to the dimensions. A star-schema model needs it as a fact.
- **Grain:** one row per team per map that has player stats (5,448 rows = 2,724 maps x 2). Carries the team's first kills, the opponent's, the lead and a text status.
- **`first_kill_status` column:** 'More first kills' / 'Fewer first kills' / 'Tied'. Reason in the next entry.
- **Tested:** leader won 1,825, lost 664, tied maps 235, the same as the Q2 answer in file 5 and the old Power BI page.
  File 6 was already joining on the full map key (tournament, stage, phase, match, map), so it was correct. Checked, since 80 maps share (tournament, match, map) across stages.

### 🔎 Design lesson: `CALCULATE` replaces filters on the same column
- A measure like `CALCULATE(..., first_kill_lead > 0)` used on a chart whose axis is `first_kill_lead` would **overwrite the axis value**, so every bar would show the overall 73.3%.
- **Fix by design:** filter on a different column (`first_kill_status`), so the axis keeps working. (Alternative: `KEEPFILTERS`, which is more advanced.)
- This is the same behaviour the `CALCULATE(..., season = 2025)` change measures rely on. Same mechanism, opposite use.

### 🔎 Design lesson: filters flow dimension to fact, not back
- The season slicer filters the facts but **not** `dim_map`, so `DISTINCTCOUNT(dim_map[map_name])` stays 13. Count keys in the fact table instead (`Map Pool Text`).
- Charts stay correct because maps with no games return blank, and visuals drop blank rows.

### 🔎 Design lesson: a new slicer can change what a measure means
- With a team slicer, `Attack Win %` becomes "share of this team's round wins that came on attack", not an attack win rate.
  It is a **map-level** measure: use it with map / tournament / season slicers.
- `More FK Win %` works per team: Paper Rex wins 78.4% of maps (102) where they get more first kills.

### 🔎 Things that may go wrong in this step
| Symptom | Likely cause and fix |
|---|---|
| `Maps Played` shows 5,720 or a doubled number | Used `COUNTROWS` on `fact_map_result`. Each map has 2 rows; use `DISTINCTCOUNT(map_played_id)`. |
| A slicer does nothing on a visual | No active relationship path from that dimension to the visual's table. Check Model view. |
| Auto-detected relationship is wrong or both-ways | Delete it and create it by hand: many-to-one, single direction. |
| "Can't create relationship: ambiguous path" | Two active paths between the same tables (usually `opponent_key`). Make `opponent_key` inactive. |
| Cannot connect after changing the server | Server must be `localhost:5433`; credentials re-entered under Edit Permissions (Database tab). |
| "Encryption not supported" prompt | Docker Postgres has no SSL locally. Accept the unencrypted connection. |
| Cannot delete the `maps` table | A visual or measure still uses it. Re-point it first. |
| Every column in the lead chart shows 73.3% | A measure filters `first_kill_lead` inside `CALCULATE`. Filter on `first_kill_status` instead. |
| Card shows 13 maps for 2025 | `DISTINCTCOUNT(dim_map[...])`: use `DISTINCTCOUNT(fact_map_result[map_key])`. |

### 🐞 I15. "I can't find the `.bak` backup file"
- **What happened:** the instructions said to "copy the .pbix to ...pbix.bak". Nothing creates that file automatically, so the folder had no backup.
- **Fix:** copy and rename it yourself in File Explorer (Ctrl + C, Ctrl + V, then rename to `valorant_dashboard_v1_backup.pbix.bak`).
  If Windows hides file extensions, turn them on (View → Show → File name extensions) so the rename doesn't end up as `.pbix.bak.pbix`.
- **Why `.bak`:** `.gitignore` excludes `*.pbix.bak`, so the backup stays on your laptop and out of GitHub. Version 1 is also safe in Git history.
- **Lesson:** my instruction assumed the file existed. Instructions for a first-timer must say who creates a thing, and where it appears.

### 🔎 Note: where "Transform data" lives
- It's in **Power BI Desktop** (the app), **Home tab → Transform data**. The ▾ next to it has *Data source settings*, which is where the server and password are changed.
- *Transform data* opens the Power Query Editor, a separate window. For a connection change you only use the dialog, then **Apply changes** in the main window.
- **Where things are in Power BI Desktop:** ribbon (top), Report / Table / Model view icons (left edge), Filters / Visualizations / Data panes (right).
- The guide's section 19 now has the full first-timer walkthrough, including where each button is.


## Sunday, 6 Dec 2026 (night): dbt on the star schema

### 🧭 D10. Add dbt (and only dbt) as the one extra tool
- **Decision:** after Docker, the Python loader and the star schema, add **dbt** to rebuild the star schema as tested models. Skipped for now: GitHub Actions, AWS S3, Snowflake (I can't yet explain those well enough to defend them).
- **Why dbt:** it is a small step from SQL I already know, it gives tests and a lineage graph, and it is common in analytics engineering roles.
- **Honest note:** for 60,000 rows dbt is not required. It is here to show how tested, ordered models work, not because the data needs it.

### 🔧 C13. dbt project `valorant_dbt/`
- Installed `dbt-postgres` in the project's `.venv`; connection in `C:\Users\<me>\.dbt\profiles.yml` (outside the repo, because of the password). Host `localhost`, port 5433, schema `dbt_star`.
- 5 dimension models + 3 fact models, 67 tests (4 custom: one row per team per map x2, row counts, first-kill leader split).
- Proof of equality with the hand-built schema: `sql/9_compare_dbt_dims.sql` and `sql/10_compare_dbt_facts.sql` (`EXCEPT` queries; surrogate keys are left out of the fact comparison because their numbering order is not guaranteed).
- `run_pipeline.ps1` now runs `dbt run` and `dbt test` at the end (`-SkipDbt` to skip).
- **Result:** `dbt run` PASS=8, `dbt test` PASS=67.

### 🐞 I16. KPI cards showed nothing (real cause)
- **What happened:** my first diagnosis was "dark text on a dark background". Inspecting the saved `.pbix` showed the real problem: two cards were `kpi` visuals (a different visual type), and the other two were *column charts* holding only a tooltip field, so they had no value to show.
- **Fix:** delete those four and add **Card (new)** visuals, one measure each.
- **Also found:** the report page is **1920 x 1080**, not 1280 x 720. Every size and position in my earlier layout tables needs to be multiplied by 1.5.
- **Lesson:** I guessed the cause from a screenshot. Opening the file would have shown the truth first.

### 🐞 I17. `dbt docs serve`: `WinError 10013`
- **What happened:** `dbt docs serve` failed with "an attempt was made to access a socket in a way forbidden by its access permissions".
- **Cause:** the default port 8080 is in use or reserved on this Windows PC (Docker and Hyper-V can reserve ports).
- **Fix:** `dbt docs serve --port 8099`. To see reserved ranges: `netsh interface ipv4 show excludedportrange protocol=tcp`.
- **Note:** the `KeyboardInterrupt` traceback at the end of the log is just Ctrl+C stopping the server. It is not an error.
- **Lesson:** a "permission denied" on a socket usually means the port, not a missing permission on your account.

---

## 🔍 Data-quality problems found (and how each was handled)

Each one was found by *looking at the data* (`DISTINCT`, `COUNT`, comparing totals) before trusting it.

| # | Problem | How it was found | Fix | Where |
|---|---|---|---|---|
| DQ1 | **Showmatches** (5 exhibition games, e.g. "Team Alpha vs Team Omega") mixed in with real matches | `SELECT DISTINCT stage` showed 'Showmatch' | `WHERE stage <> 'Showmatch'` | file 4, FIX 1 |
| DQ2 | **Numbers stored as text**: `'13'`, `'62%'`, `'4.0'` | looking at sample rows | `CAST`, `REPLACE('%','')`, double cast for `'4.0'` | file 4, FIX 2 |
| DQ3 | **Empty cells** for missing values | sample rows / NULL counts | `NULLIF(x,'')` → NULL, never 0 | file 4, FIX 3 |
| DQ4 | **NRG is called "Mega Minors"** in every file (165 maps), while match names say "NRG vs …" and the teams ID file has NRG (id 1034) | checked if each team name appears in its match name: only "Mega Minors" failed | `CASE WHEN team = 'Mega Minors' THEN 'NRG'` | file 4, FIX 4 |
| DQ5 | **3 rows per player per map** (side = both / attack / defend) **plus "All Maps" total rows** → every stat counted about 3× | `DISTINCT side`; map counts showed 'All Maps' as the biggest "map" | keep `side = 'both' AND map <> 'All Maps'` | file 4, FIX 5 |
| DQ6 | **5 agents in 5 columns**, so you can't `GROUP BY agent` | table structure | 5 SELECTs stacked with `UNION ALL` | file 4, FIX 6 |
| DQ7 | **Agent name capitalization differs** between files ('Killjoy' vs 'killjoy') | comparing files | `LOWER()` | file 4, FIX 7 |
| DQ8 | **1 map has no attack/defense numbers** (Team Liquid vs Karmine Corp, Split: 13–6, but sides all 0) | check: attack + defense + overtime should equal the score | kept for winner stats, skipped in Q1 | file 4 CHECK 2, file 5 Q1 |
| DQ9 | **136 maps have no player stats** (mostly China league games). VLR.gg simply doesn't have them | NULL first kills grouped by tournament | kept as NULL; Q2 skips these maps | file 5 Q2 |
| DQ10 | **The source's own summary file (`maps_stats.csv`) has attack and defense swapped on ~45% of maps** (537 of 1,186 single-map rows mirrored) | (version 1) compared its attack % with ours, map by map | not used. We calculate from raw scores instead. Proof our numbers are right: the first half of a Valorant map is always exactly 12 rounds, and all 2,859 maps with side data pass that check | v1 analysis, LEARNING_LOG |
| DQ11 | **Duplicate ID** in the IDs file (one map with two game IDs) | duplicate-key check | (version 1) kept the ID used in other files; v2 doesn't need the IDs file | v1 only |
| DQ12 | **16 team-maps have no agent data** (`team_agents` covers 5,704 of the 5,720 team-maps). The other 5,704 are fully consistent: each matches exactly one map, and its win/loss flag agrees with the map's winner in all 5,704 | found while building the star schema (5,720 vs 5,704 rows) | kept; `fact_agent_pick` simply has no rows for those 16; agent stats use only maps that have agent data | file 7, guide section 18 |

### Why DQ10 matters (best interview story)
> "The dataset came with a pre-calculated attack/defense summary. Instead of trusting it, I calculated the same numbers
> from raw scores and compared them. 45% didn't match. They were mirror images, attack and defense swapped. To decide which
> side was right, I used a game rule: the first half is always 12 rounds, so the raw scores must always contain a 12-round
> half. All 2,859 maps passed. So the summary file was wrong, and I built everything from the raw scores."

This shows: not trusting data blindly, comparing two sources, and using domain knowledge to validate.

---

## Results checkpoint (version 2, run on 5 Dec 2026)

- Loaded: 2,865 maps · 119,421 player rows · 5,704 team-agent rows
- Clean: 2,860 maps · 28,600 player-map rows · 28,520 team-agent-map rows
- Q1: all maps between 49.3% and 51.3% attack win rate (Bind most attack-sided, Haven/Ascent/Sunset most defense-sided)
- Q2: team with more first kills won 73.3% of maps that had a first-kill leader
- Q3: Omen 64% pick rate / 49.7% win rate; Chamber 11% / 55.6%

---

## Template for new entries

```
### 🐞 I#. Short title
- What happened:
- How it was spotted:
- Fix:
- Lesson:
```
