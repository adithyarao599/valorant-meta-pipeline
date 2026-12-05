# Project Guide: Valorant Pro Meta (SQL + Power BI)

This guide explains **every part of the project**: what it is, why it was done this way, and why not some other way.
Read it top to bottom once, then use it as a reference. The history (what went wrong and what changed) is in `LEARNING_LOG.md`.

---

## 1. What this project is

We take two seasons of professional Valorant data (VCT 2025 and 2026, **2,860 maps**), load it into a PostgreSQL database,
clean it with SQL, answer three questions with SQL, and then show the answers in a Power BI dashboard.

**The three questions**
1. **Attack vs defense:** do some maps favor the attacking side or the defending side?
2. **First kills:** does the team that gets more first kills (the first kill of a round) usually win the map?
3. **Agent meta:** which agents are picked the most, and do the popular ones actually win more?

**Why these questions?** Each one is a classic analyst question in disguise:
- Q1 is a *ratio comparison across categories* ("conversion rate by region").
- Q2 is *does a leading indicator predict the outcome* ("do users who do X in week 1 stay longer?").
- Q3 is *popularity vs performance* ("our most-used feature isn't our best-performing one").
Being able to say this in an interview shows you think like an analyst, not just a gamer.

---

## 2. The big picture

```
 CSV files (Kaggle)          PostgreSQL database                              Power BI
 ─────────────────     ──────────────────────────────────────────────     ────────────
 maps_scores.csv   ─┐   raw schema              clean schema
 overview.csv      ─┼─▶ (data exactly as   ─▶   (problems fixed,     ─▶   SQL answers  ─▶  dashboard
 teams_picked_     ─┘    in the CSV, all        proper numbers)            (file 5)
 agents.csv              TEXT)
        file 2 loads     file 1 creates          file 4 builds
```

### Why two layers (raw and clean) instead of fixing data while loading?
- **Raw = a safety copy.** If a cleaning rule is wrong, fix file 4 and run it again. No need to reload anything.
- **You can always prove what the source said.** If someone asks "is that number right?", you compare clean with raw.
- **It is how real companies work.** Teams call these layers *raw → clean* or *bronze → silver → gold*. Same idea.

**Why not more layers?** The first version of this project had three layers and a star schema (9 tables).
That's the "professional" design, but it was too much to learn at once. It comes back later (section 10).

---

## 3. Tools: what and why

| Tool | What it does here | Why this one | Why not the alternatives |
|---|---|---|---|
| **PostgreSQL** | Stores the data and runs the SQL | You already use it at work. Free, very popular in job descriptions, and full-featured | **MySQL**: similar, but you'd learn new quirks. **SQLite**: too limited for showing real database skills. **Excel**: can't handle 119,000 rows comfortably and isn't SQL |
| **pgAdmin** | Window for writing and running SQL | Installed with PostgreSQL, easy to see tables | **DBeaver** works too, but it's one more install |
| **psql (SQL Shell)** | Runs the load file (file 2) | Only psql understands `\copy`, the easy way to load a CSV from your laptop | pgAdmin's Import button works, but you click through it 6 times, and it can't be saved and re-run as a file |
| **Power BI** | The dashboard | You already use it at work. Huge in India and in BI job postings | **Tableau**: equally good, but new to learn. **Python charts**: not the goal of phase 1 |
| **Git + GitHub** | Saves versions and shows the project publicly | Every recruiter checks GitHub. Your commits show how the project grew | Google Drive keeps files, not history, and isn't where tech recruiters look |
| **Kaggle dataset** | The data source | Free, two full seasons, already in CSV | **Riot's official API** gives no personal keys for VALORANT. **An unofficial API** is phase 2. Start simple first |

---

## 4. The data

### Where it comes from
Kaggle dataset **"Valorant Champion Tour 2021–2026 Data"** by Ryan Luong. It was collected (scraped) from **VLR.gg**,
the main stats website for pro Valorant.

### Why only 2025 and 2026
- They're the **two most recent complete seasons** (2026 ended with Champions in October).
- Two seasons let us compare how things changed, without too much data for a first project.

### The 3 files we use (out of 22 per year)

| CSV file | Raw table | One row means… | Used for |
|---|---|---|---|
| `matches/maps_scores.csv` | `raw.map_scores` | one map played (score, attack rounds, defense rounds) | Q1, Q2 |
| `matches/overview.csv` | `raw.player_stats` | one player on one map (kills, first kills, rating…) | Q2, player stats |
| `agents/teams_picked_agents.csv` | `raw.team_agents` | one team on one map, with its 5 agents and win/loss | Q3 |

**Why not the other files?** We kept the questions small, and these three answer all of them.
- `kills.csv`, `rounds_kills.csv`, `eco_*`: round-by-round detail (100+ MB). Too much for phase 1.
- `players_stats.csv`, `agents_pick_rates.csv`, `maps_stats.csv`: **pre-calculated summaries**. We calculate our own from
  the detailed data. That's more impressive, and we found `maps_stats.csv` has errors (LEARNING_LOG, issue DQ10).
- `scores.csv`, `draft_phase.csv`, ID files: useful for extras (series results, map bans) later.
  They're still in the `data` folder.

### Why the CSV file names were NOT renamed
Raw data should stay **exactly as downloaded**. Then anyone can download the dataset from Kaggle and run your project
without renaming anything. The friendly names live in the **database tables** instead (`overview.csv` → `raw.player_stats`).

---

## 5. Folder and file naming

```
Valorant/
  data/                    the CSVs (not uploaded to GitHub, too big and not yours to publish)
  sql/
    1_create_tables.sql
    2_load_data.sql
    3_check_data.sql
    4_clean_data.sql
    5_answer_questions.sql
  docs/
    PROJECT_GUIDE.md       this file
    LEARNING_LOG.md        every issue, change and decision
  powerbi/                 the .pbix dashboard goes here
  README.md                the project's front page on GitHub
  .gitignore               tells Git which files NOT to upload (data/)
```

- **Numbers in file names** (`1_`, `2_`…) show the run order at a glance and keep the files sorted.
- **Names say what the file does** (`clean_data`, not `staging`), so a beginner or a recruiter understands without reading the code.
- **Column names are plain words** (`team_a_attack`, not `team_a_attacker_score`; `phase`, not `match_type`).

---

## 6. Step by step

### File 1: `1_create_tables.sql`: build the empty structure
**Run in:** pgAdmin (connected to Valorant) or psql.
**What it does:** deletes old leftovers, creates the `raw` and `clean` schemas, and creates 3 empty raw tables.

Key ideas:
- **Schema** = a folder inside the database. `raw.map_scores` means "the table map_scores in the folder raw".
- **Why every column is TEXT:** raw data has `'62%'`, `'1:02:40'` and empty cells. With number columns, one odd value
  makes the whole load fail. With TEXT, everything loads and file 4 converts it carefully.
- **Column order must match the CSV**, because `\copy` matches columns by position.
- `DROP SCHEMA ... CASCADE` deletes the schema *and everything inside it*. It's safe here because file 2 reloads everything.

✅ **You should see:** `DROP SCHEMA` / `CREATE SCHEMA` / `CREATE TABLE` messages, no errors.

### File 2: `2_load_data.sql`: load the CSVs
**Run in:** psql only: `\i 'D:/Data_Project/Valorant/sql/2_load_data.sql'`
**What it does:** copies the 6 CSV files (3 per season) into the 3 raw tables.

Key ideas:
- `\copy table FROM 'file' WITH (FORMAT csv, HEADER true)`: read a CSV from your laptop into a table, skipping the header line.
- `TRUNCATE` empties the tables first, so running the file twice doesn't create duplicates. This property is called
  being **idempotent** (same result however many times you run it), a word interviewers like.
- `\set ON_ERROR_STOP on`: stop at the first error instead of silently continuing.
- **Forward slashes** in Windows paths (`D:/...`): psql treats a backslash as the start of a command.

✅ **You should see:** `COPY 1277`, `COPY 53106`, `COPY 2540`, `COPY 1588`, `COPY 66315`, `COPY 3164`.

### File 3: `3_check_data.sql`: make sure the load worked
**Run in:** pgAdmin, one query at a time.
**What it does:** counts rows and compares them with the expected numbers, then shows sample rows and distinct values.

Why: a load can "succeed" with the wrong file, or the same file twice. **Always count after loading.**
The `DISTINCT` queries are how most of the problems in file 4 were discovered: look at the data before trusting it.

✅ **You should see:** 2,865 / 119,421 / 5,704 rows, matching the expected column.

### File 4: `4_clean_data.sql`: fix the problems
**Run in:** pgAdmin (whole file) or psql.
**What it does:** reads the raw tables and creates 3 clean tables with the 7 fixes listed at the top of the file.

| Clean table | One row means… | Rows |
|---|---|---|
| `clean.maps` | one map, with numbers instead of text and a `winner` column | 2,860 |
| `clean.player_stats` | one player on one map (only the `both` rows) | 28,600 = 2,860 × 10 players ✔ |
| `clean.team_agents` | one team + one map + one agent | 28,520 = 5,704 × 5 agents ✔ |

Key ideas:
- `CREATE TABLE x AS SELECT ...`: save a query result as a new table.
- `CAST(x AS INT)`: convert text to a number. **Double cast** `CAST(CAST(x AS NUMERIC) AS INT)` because `'4.0'` can't go straight to INT.
- `NULLIF(x, '')`: empty text → NULL. **NULL means "unknown"**, which is different from 0. A player with unknown kills
  didn't get 0 kills, so averages must skip them (and AVG does skip NULLs automatically).
- `COALESCE(x, 0)`: NULL → 0. Used only for overtime, where empty really does mean "no overtime rounds".
- `CASE WHEN ... THEN ... ELSE ... END`: if/else, used for the NRG fix and for the winner.
- `UNION ALL`: stack query results on top of each other. Used to turn 5 agent columns into 5 rows.
  (`UNION` without ALL would also remove duplicates. We want to keep every row, and ALL is faster.)
- `WITH base AS (...)`: a **CTE**, a named temporary result. Write the fixes once, reuse them 5 times.

**Why tables and not views?** A view re-runs its query every time it's used. Tables are simpler to understand
("the data is saved there"), and Power BI loads them faster.

✅ **You should see:** a final result of 2,860 / 28,600 / 28,520.

### File 5: `5_answer_questions.sql`: the analysis
**Run in:** pgAdmin, highlight one query, press F5.
- **Part A (warm-up):** `COUNT`, `GROUP BY`, `ORDER BY`, `LIMIT`, `AVG`, `HAVING`. Master these first.
- **Part B (the 3 questions):** each query has a comment block explaining the idea before the code.

Concepts worth understanding deeply:
- **`WHERE` vs `HAVING`:** WHERE filters rows *before* grouping. HAVING filters groups *after* grouping
  (for example "agents picked at least 50 times").
- **`100.0` instead of `100`:** integer ÷ integer gives an integer in SQL (51 ÷ 100 = 0). One decimal number forces decimal maths.
- **The 1/0 trick:** if `won` is 1 or 0, then `AVG(won)` is exactly the win rate.
- **Joining the same table twice (Q2):** `team_first_kills` is joined as `a` (for team A) and as `b` (for team B),
  so one map row can show both teams' first kills side by side.

---

## 7. SQL cheat sheet (everything used in this project)

| SQL | Meaning |
|---|---|
| `SELECT a, b FROM t` | show columns a and b from table t |
| `WHERE` | keep only rows that match a condition |
| `GROUP BY x` | make one result row per value of x |
| `COUNT(*)`, `SUM(x)`, `AVG(x)` | count rows, add up, average (NULLs are skipped) |
| `HAVING` | filter after GROUP BY |
| `ORDER BY x DESC` | sort, biggest first |
| `LIMIT 10` | only the first 10 rows |
| `JOIN ... ON` | combine two tables where the ON condition matches |
| `WITH name AS (...)` | CTE: a named temporary result |
| `CASE WHEN ... THEN ... ELSE ... END` | if / else |
| `CAST(x AS INT)` | convert type |
| `NULLIF(x, '')` | '' → NULL |
| `COALESCE(x, 0)` | NULL → 0 |
| `UNION ALL` | stack results vertically |
| `DISTINCT` | each value only once |
| `ROUND(x, 1)` | round to 1 decimal |
| `SUBSTRING(x FROM '20[0-9][0-9]')` | pull out the first part of x that looks like a year |
| `<>` | not equal |

---

## 8. Results so far

| Question | Answer |
|---|---|
| Q1 Attack vs defense | **Every map is balanced** (49.3%–51.3% attack win rate). Bind leans most to attack (51.3%); Haven, Ascent and Sunset lean slightly to defense (49.3%). Pro Valorant is very evenly designed. |
| Q2 First kills | The team with more first kills **won 1,825 of 2,489 maps (73.3%)** that had a first-kill leader (235 maps were tied). Shown another way: 67% of all 2,724 maps with stats. |
| Q3 Agent meta | **Omen** is in 64% of team compositions but wins only 49.7%. **Chamber** wins 55.6% with an 11% pick rate. Breach (46.7%) and Deadlock (46.0%) underperform. |
| Warm-up | G2 Esports won the most maps (136). Lotus was played the most (438 times). |

---

## 9. How to talk about it in an interview

**30-second version:**
> "I built a SQL analytics project on two seasons of pro Valorant data, about 2,900 maps and 120,000 player rows.
> I loaded the raw CSVs into PostgreSQL, built a cleaning layer that fixed seven data-quality problems (including a
> team mislabeled across every file, and stats that would have been triple-counted), and answered three questions
> with SQL. For example, I found the team with more first kills wins 73% of maps. Then I built a Power BI dashboard on top."

**Questions you should be ready for**
- *Why keep a raw layer?* So bad cleaning can be fixed by rerunning, and you can always trace a number back to the source.
- *What was the hardest data problem?* The player file had three rows per player per map (both/attack/defend) plus
  "All Maps" rows. Summing without filtering would have tripled every stat. Found it by checking `DISTINCT side` and row counts.
- *How do you know your numbers are right?* Row counts at every step (28,600 = 2,860 maps × 10 players), and a check
  that every map's attack + defense + overtime rounds add up to its score.
- *Why NULL instead of 0 for missing stats?* 0 means "had none". NULL means "unknown". Using 0 would drag averages down.
- *What would you do with more time?* Exactly section 10.

---

## 10. What comes next (step by step, harder each time)

1. **Power BI dashboard** (next): connect to the `clean` tables, write DAX measures for win %, attack %, pick rate.
2. **Phase 1b, harder SQL:** window functions (`RANK`, `LAG`) for season-to-season changes; a **star schema** (fact and
   dimension tables) for faster, cleaner Power BI models; more data-quality tests.
3. **Phase 2:** Python script that pulls new matches from an API.
4. **Phase 3:** cloud data lake (AWS S3).
5. **Phase 4:** Snowflake warehouse + dbt.
6. **Phase 5:** automation with GitHub Actions.

---

## 11. Where to run what (tool cheat sheet)

| Task | Tool | Why |
|---|---|---|
| Files 1, 3, 4, 5 (normal SQL) | **pgAdmin** Query Tool | Comes with PostgreSQL, shows results as a grid |
| File 2 (`\copy`) | **psql** (SQL Shell) | Only psql understands `\copy` |
| Git commands | **VS Code terminal** (or Git Bash) | Opens right inside the project folder |

**Not SQL Server Management Studio (SSMS):** SSMS only works with Microsoft SQL Server, a different database product.
It can't connect to PostgreSQL. (Like Excel can't open a Photoshop file: both are files, but different formats.)
**VS Code** *can* run PostgreSQL queries with an extension, but that's an extra setup step, so pgAdmin is used here.

### Running a file in pgAdmin
1. Left panel: Servers → PostgreSQL → Databases → **Valorant** (click it, so it's selected).
2. Top menu: Tools → **Query Tool**. Check that the tab title says `Valorant/postgres@...`.
3. Folder icon (Open File) → pick the `.sql` file.
4. Run everything: **F5**. Run one query: highlight it with the mouse, then **F5**.
5. Results appear in the Data Output panel at the bottom.

---

## 12. Git and GitHub setup (one time)

**Words first**
- **Repository (repo):** a project folder that Git tracks. Every saved version is kept.
- **Commit:** a saved snapshot with a message ("what I changed"). Like a save point in a game.
- **Push:** upload your commits to GitHub so others (recruiters) can see them.
- **.gitignore:** a list of files Git should never upload. Ours excludes `data/` (big, and not our data to publish).

**Steps**
1. Check Git is installed: in a terminal, `git --version`. If not, install it from git-scm.com (default options are fine).
2. Tell Git who you are (once per laptop):
   `git config --global user.name "Your Name"` and `git config --global user.email "you@example.com"`
   (use the same email as your GitHub account).
3. On github.com: **+** → New repository → name `valorant-meta-pipeline` → Public →
   **do not** tick "Add a README" (we already have one) → Create.
4. In VS Code: File → Open Folder → `D:\Data_Project\Valorant` → Terminal → New Terminal, then:
   ```bash
   git init                      # turn this folder into a repo
   git status                    # see what Git will track (data/ must NOT be listed)
   git add .                     # stage every file (except .gitignore'd ones)
   git commit -m "Phase 1: SQL pipeline for VCT 2025-2026 data, with docs"
   git branch -M main            # name the main branch 'main'
   git remote add origin https://github.com/<your-username>/valorant-meta-pipeline.git
   git push -u origin main       # upload; a browser window asks you to sign in to GitHub the first time
   ```
5. Refresh the GitHub page: you should see README, `sql/`, `docs/`, and no CSV files.

**Every time after that:** `git add .` → `git commit -m "what changed"` → `git push`.
Small commits with clear messages show recruiters how the project grew.

---

## 13. Power BI dashboard

### Why do Q2's logic in SQL (file 6) and not in Power BI?
Q2 needs the same table joined twice plus an if/else label. That's easy in SQL and awkward in DAX.
**Rule of thumb: heavy logic in SQL, display in Power BI.** It also means the SQL and the dashboard can never disagree.

### Connecting
1. Power BI Desktop → **Get Data** → **PostgreSQL database**.
2. Server: `localhost` · Database: `Valorant` · Data Connectivity mode: **Import**.
   - **Import** copies the data into the Power BI file: fast and works offline. Our data is small (≈60k rows), so Import is right.
   - **DirectQuery** asks the database every time you click. That's for huge or constantly changing data. Not needed here.
3. Login: choose **Database** (not Windows) → user `postgres` + your password.
4. In the Navigator, tick: `clean.maps`, `clean.player_stats`, `clean.team_agents`, `clean.map_first_kills` → **Load**.

### Why no relationships between the tables (yet)?
Each report page answers one question from **one** table, so the tables don't need to filter each other.
Relationships (a star schema) come in phase 1b. That's when a single "season" or "team" slicer should filter every visual.

### Page plan
| Page | Question | Table | Main visual |
|---|---|---|---|
| 1 Attack vs Defense | Q1 | maps | bar chart: Attack Win % by map, with a 50% line |
| 2 First Kills | Q2 | map_first_kills | donut of outcomes + "73.3%" card + win % by first-kill lead |
| 3 Agent Meta | Q3 | team_agents | scatter: pick rate vs win rate per agent |

### DAX measures (and what each piece means)
```DAX
Attack Win % =
DIVIDE(
    SUM(maps[team_a_attack]) + SUM(maps[team_b_attack]),
    SUM(maps[team_a_attack]) + SUM(maps[team_b_attack]) + SUM(maps[team_a_defense]) + SUM(maps[team_b_defense])
)
```
- `DIVIDE(a, b)` is like a / b but returns blank instead of an error when b = 0. Always prefer it.
- The map with no side data has all zeros, so it adds nothing to either sum. No filter needed.

```DAX
More FK Win % =
DIVIDE(
    CALCULATE(COUNTROWS(map_first_kills), map_first_kills[outcome] = "More first kills WON"),
    CALCULATE(COUNTROWS(map_first_kills), map_first_kills[outcome] <> "Tie on first kills")
)
```
- `CALCULATE(expression, filter)` = "work out this expression, but only for rows matching the filter".

```DAX
Agent Win % = AVERAGE(team_agents[won])

Times Picked = COUNTROWS(team_agents)

Pick Rate % =
DIVIDE(
    COUNTROWS(team_agents),
    CALCULATE(COUNTROWS(team_agents), ALL(team_agents[agent])) / 5
)
```
- `ALL(team_agents[agent])` = ignore the agent filter, so the bottom of the fraction is *all* team-maps.
  It still respects other filters, like a season slicer. Divide by 5 because each team-map has 5 agent rows.

```DAX
Attack Bar Color = IF( [Attack Win %] >= 0.5, "#E8553E", "#3B7DDD" )
```
- Returns a color code: red-orange for attack-sided maps, blue for defense-sided ones. Used via Bars → Colors → fx → Field value.

```DAX
Maps = COUNTROWS(map_first_kills)
```

Format all % measures as Percentage (Measure tools → Format → %), 1 decimal.

### Page 2 details (First Kills)
| Visual | Fields | Shows |
|---|---|---|
| Card | `More FK Win %` | the headline: 73.3% |
| Donut | Legend `outcome`, Values `Maps` | how many maps were won / lost / tied by the first-kill leader |
| Column chart | X `first_kill_lead` (categorical, filtered 1–10), Y `More FK Win %` | win % grows with the size of the lead: +1 = 54.5%, +5 = 82.4%, +9 = 94.6% |
| Slicer | `map_first_kills[season]` | switch seasons |

Why filter the lead to 1–10: above 10, very few maps exist (32 maps at +11, fewer after), so those percentages jump around.
Small samples give unreliable percentages, a key analyst habit to mention.
