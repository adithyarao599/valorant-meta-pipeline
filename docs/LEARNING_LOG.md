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
