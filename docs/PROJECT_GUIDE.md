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
2. **Phase 1b, harder SQL (done, see section 18):** window functions (`RANK`, `LAG`) and a **star schema** (fact and
   dimension tables). Next: more data-quality tests.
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

---

## 14. Professional redesign (page 1: Attack vs Defense)

Version 1 of the dashboard was committed first (`Dashboard v1: pages 1 and 2 (basic layout)`), so GitHub shows the before and after.

### What makes a dashboard look "professional"
None of it needs advanced Power BI. It's habits:
1. **One look everywhere:** a theme file sets colors, fonts, card style and page background once.
2. **A header:** title, one line about the data, and the filter (season) in a fixed place.
3. **Headline numbers first:** a row of 4 KPI cards before any chart.
4. **One clear main chart:** bars that show *distance from 50%*, not raw % on a zoomed axis.
5. **A written takeaway and honest footnotes:** what to notice, and what was excluded.
6. **Alignment:** everything on a grid, same gaps everywhere.

### Step 1: import the theme
View → Themes → **Browse for themes** → `powerbi/valorant_theme.json`.
- **What it is:** a JSON file with colors and default formatting. Power BI applies it to every visual.
- **Why a file and not formatting by hand:** one change updates every page, and it's saved in Git like code.
- What ours sets: attack red-orange `#E8553E`, defense blue `#3B7DDD`, light grey page `#F5F6F8`,
  white visuals with a thin border and rounded corners, Segoe UI font.

### Step 2: canvas and grid
- Click an empty spot on the canvas → Format → Canvas settings → **16:9 (1280 × 720)**.
- View → tick **Gridlines** and **Snap to grid**.
- Position every visual with Format → General → Properties → **Size and position** (type the numbers; don't drag by eye).

### Page 1 layout (x, y, width, height in pixels)
| Element | x | y | w | h |
|---|---|---|---|---|
| Header band (rectangle, fill `#1F2329`, no border) | 0 | 0 | 1280 | 72 |
| Title text box (white, 20 pt, bold) | 24 | 8 | 760 | 34 |
| Subtitle text box (light grey `#C9CDD3`, 11 pt) | 24 | 40 | 760 | 26 |
| Season slicer (tile style) | 1000 | 16 | 256 | 40 |
| Page navigator | 24 | 84 | 420 | 32 |
| KPI card 1–4 | 24 / 336 / 648 / 960 | 128 | 296 | 96 |
| Main chart (difference from 50%) | 24 | 240 | 800 | 400 |
| Season change table | 840 | 240 | 416 | 260 |
| Key insight text box | 840 | 512 | 416 | 128 |
| Footnote text box (9 pt, grey) | 24 | 652 | 1232 | 52 |

Rule used: 24 px outside margin, 16 px gap between visuals. Same gaps everywhere = looks designed.

### Step 3: new measures (all on the `maps` table)
```DAX
Maps Played = COUNTROWS(maps)

Rounds Played =
SUM(maps[team_a_attack]) + SUM(maps[team_b_attack]) + SUM(maps[team_a_defense]) + SUM(maps[team_b_defense])

Overtime Maps % =
DIVIDE(
    COUNTROWS(FILTER(maps, maps[team_a_overtime] + maps[team_b_overtime] > 0)),
    COUNTROWS(maps)
)

Top Attack Map =
VAR per_map = ADDCOLUMNS(VALUES(maps[map]), "win", [Attack Win %])
RETURN MAXX(TOPN(1, per_map, [win], DESC), maps[map])

Top Attack Map Win % = MAXX(VALUES(maps[map]), [Attack Win %])

Diff vs 50% = [Attack Win %] - 0.5

Attack Win % 2025 = CALCULATE([Attack Win %], maps[season] = 2025)
Attack Win % 2026 = CALCULATE([Attack Win %], maps[season] = 2026)

Change 25 to 26 =
IF(
    NOT ISBLANK([Attack Win % 2025]) && NOT ISBLANK([Attack Win % 2026]),
    [Attack Win % 2026] - [Attack Win % 2025]
)

Change Color = IF([Change 25 to 26] >= 0, "#E8553E", "#3B7DDD")
```
What the new pieces mean:
- `FILTER(table, condition)` returns only the rows that match. Needed here because the condition adds two columns together.
- `VALUES(maps[map])` = the list of maps currently visible. `ADDCOLUMNS` gives each one its attack win %.
  `TOPN(1, ..., DESC)` keeps the highest, and `MAXX` pulls out its name. (A card can only show one value, so the measure has to pick one.)
- `VAR ... RETURN` = save a step under a name, then use it. It makes long DAX readable.
- `Diff vs 50%`: 51.3% becomes +1.3%. Bars now grow left (defense) or right (attack) from a zero line,
  so no zoomed axis is needed. That's a **diverging bar chart**.
- `CALCULATE([Attack Win %], maps[season] = 2025)` **replaces** any season filter. So even when the slicer says 2026,
  this measure still shows 2025. That's why the change table works no matter what the slicer says.
- `Change 25 to 26` is blank when a map was played in only one season (Breeze, Summit: 2026 only; Icebox: 2025 only),
  so those maps drop out of the change table instead of showing a fake change.

Formats (Measure tools → Format):
- `Maps Played`, `Rounds Played`: whole number with thousands separator.
- `Overtime Maps %`, `Top Attack Map Win %`: Percentage, 1 decimal.
- `Diff vs 50%`, `Change 25 to 26`: Custom format `+0.0%;-0.0%;0.0%` (shows the + sign).

### Step 4: build the visuals
1. **Header:** Insert → Shapes → Rectangle (fill `#1F2329`, border off). Insert → Text box for the title
   `Attack vs Defense: which maps favor which side?` and the subtitle
   `VCT pro matches · 2025–2026 seasons · 2,860 maps · regulation rounds only`.
2. **Season slicer:** Slicer with `maps[season]` → Format → Slicer settings → Style **Tile**; turn off the slicer header.
   (Newer Power BI versions also have a **Button slicer** visual; either is fine.)
3. **Page navigator:** first rename the pages (double-click a page tab): `Attack vs Defense`, `First Kills`.
   Then Insert → Buttons → **Navigator → Page navigator**. It creates one button per page and updates automatically when page 3 is added.
   In Power BI Desktop, Ctrl + click a button to use it.
4. **KPI cards:** use **Card (new)** (just "Card" in the newest versions), one measure each, title on, category label off:
   | Card | Measure | Expected (both seasons) |
   |---|---|---|
   | Maps analysed | `Maps Played` | 2,860 |
   | Attack win % (all maps) | `Attack Win %` | 50.0% |
   | Most attack-sided map | `Top Attack Map` (+ `Top Attack Map Win %` as a second value or reference label) | Bind · 51.3% |
   | Maps that went to overtime | `Overtime Maps %` | 10.9% |
5. **Main chart:** copy the old bar chart, or start a new **Clustered bar chart**:
   Y-axis `map`, X-axis `Diff vs 50%`. Sort by `Diff vs 50%` descending (… → Sort axis).
   Bars → Colors → fx → Field value → `Attack Bar Color` (the measure from section 13 still works).
   Remove the old 45–55% axis zoom (set min/max back to Auto). Data labels on. Gridlines off.
   Title: `Attack win % minus 50%  (right = attack-sided, left = defense-sided)`.
6. **Season change table:** **Table** visual with `map`, `Attack Win % 2025`, `Attack Win % 2026`, `Change 25 to 26`.
   - Filters pane → `Change 25 to 26` → **is not blank**.
   - Sort by `Change 25 to 26` ascending (biggest drop first).
   - Cell elements → `Change 25 to 26` → Font color → fx → Field value → `Change Color`.
   - Rename columns in the visual (double-click the field in the Columns well): `Map`, `2025`, `2026`, `Change`.
   - Title: `How each map moved from 2025 to 2026`.
7. **Key insight text box:**
   *Overall, attack and defense are almost perfectly balanced (50.0%). Bind leans most to attack (+1.3 pts);
   Haven, Ascent and Sunset lean to defense (−0.7). The bigger story is change: Corrode swung 4.2 pts towards defense
   from 2025 to 2026, while Haven and Sunset moved about 2 pts towards attack.*
8. **Footnote text box:**
   *Attack/defense win % uses regulation rounds only (overtime rounds have no fixed side split). One map with missing side data
   (Team Liquid vs Karmine Corp, Split) adds 0 rounds. Showmatches removed. Source: Kaggle "Valorant Champion Tour 2021–2026 Data" (VLR.gg).*

### Step 5: check against SQL (always)
| Check | Expected |
|---|---|
| Season slicer empty | 2,860 maps · 50.0% · Bind 51.3% · 10.9% |
| Slicer = 2025 | 1,272 maps · attack 49.9% · Bind tops at 52.0% |
| Slicer = 2026 | 1,588 maps · attack 50.1% |
| Change table (any slicer) | Corrode −4.2%, Pearl −2.4%, Bind −1.5%, …, Sunset +2.0%, Haven +1.9% |
| Main chart | Bind +1.3% at the top · Haven / Ascent / Sunset −0.7% at the bottom |

Season values per map (for checking the change table):
Abyss 48.9 → 50.1 · Ascent 48.7 → 50.0 · Bind 52.0 → 50.5 · Corrode 51.8 → 47.6 · Fracture 48.9 → 50.4 ·
Haven 48.2 → 50.1 · Lotus 50.7 → 50.5 · Pearl 51.0 → 48.6 · Split 50.3 → 51.1 · Sunset 48.1 → 50.1.

Small differences (±0.1) in the change column are rounding: Power BI subtracts the unrounded values.

---

## 15. Page 1, dark version (matching the mockup exactly)

Goal: rebuild page 1 to look like the dark mockup: title + subtitle, season pills, text tabs, 4 KPI cards with a colored
value and a small line under it, a diverging bar chart, a "Biggest moves" table, an insight box with an orange bar, and a source line.

### Colors used (write them down; reuse them everywhere)
| Use | Hex |
|---|---|
| Page background | `#1A1A1A` |
| Visual (card) background | `#262626` |
| Borders, table lines | `#3A3A3A` |
| Main text | `#F2F2F2` |
| Secondary text (subtitles, footnote) | `#A6A6A6` |
| Attack (orange) | `#E07B39` |
| Defense (blue) | `#5B78E5` |

### Theme: `powerbi/valorant_theme_dark.json`
View → Themes → Browse for themes. Two things to know:
- **A theme does not override formatting you already set by hand on a visual.** Visuals formatted manually keep their colors.
  To let the theme take over: select the visual → Format pane → (top-right ⋯ or bottom of each section) **Reset to default**.
- If Power BI shows an error when importing, the message names the bad property. Note it in the learning log.

### New measures (on `maps`)
```DAX
Maps Analysed =
COUNTROWS(FILTER(maps, maps[team_a_attack] + maps[team_b_attack] + maps[team_a_defense] + maps[team_b_defense] > 0))

Map Pool Text = DISTINCTCOUNT(maps[map]) & " map pool"

Low Attack Map Win % = MINX(VALUES(maps[map]), [Attack Win %])

Most Defense Maps =
VAR per_map = ADDCOLUMNS(VALUES(maps[map]), "win", ROUND([Attack Win %], 3))
VAR low = MINX(per_map, [win])
RETURN CONCATENATEX(FILTER(per_map, [win] = low), maps[map], ", ", maps[map], ASC)

Spread Pts = ([Top Attack Map Win %] - [Low Attack Map Win %]) * 100

Balance Text = IF([Spread Pts] <= 3, "very balanced pool", "some maps lean hard")

Move Text =
FORMAT([Attack Win % 2025] * 100, "0.0") & " → " & FORMAT([Attack Win % 2026] * 100, "0.0")

Change Pts = [Change 25 to 26] * 100

Abs Change = ABS([Change 25 to 26])
```
Update the two color measures to the mockup colors:
```DAX
Attack Bar Color = IF([Attack Win %] >= 0.5, "#E07B39", "#5B78E5")
Change Color     = IF([Change 25 to 26] >= 0, "#E07B39", "#5B78E5")
```
Why these work:
- `Maps Analysed` leaves out the one map with no side data (Team Liquid vs Karmine Corp), so the card says 2,859, matching the footnote.
- `Most Defense Maps`: Haven 49.26%, Sunset 49.29%, Ascent 49.33% are only equal **after rounding**.
  `ROUND(..., 3)` makes them tie, then `CONCATENATEX` joins every map at the lowest value into one text: `Ascent, Haven, Sunset`.
- `&` joins text in DAX. `FORMAT(number, "0.0")` turns a number into text with 1 decimal.

Formats: `Maps Analysed` whole number with separator · `Low Attack Map Win %` Percentage 1 decimal ·
`Spread Pts` custom `0.0" pts"` · `Change Pts` custom `+0.0;-0.0;0.0`.

### KPI cards (Card (new))
For each card: put the main measure in **Data** and the small text measure in **Reference labels**.
Then in Format: **Title on** (this is the top label), **Label (category) off**, Callout value font color as below,
Reference labels → **Title off**, Value font color `#A6A6A6`, size 10. Layout of reference labels: below the value.

| Card title | Data (value) | Value color | Reference label | Shows |
|---|---|---|---|---|
| Maps analysed | `Maps Analysed` | `#F2F2F2` | `Map Pool Text` | 2,859 · 13 map pool |
| Most attack-sided | `Top Attack Map Win %` | `#E07B39` | `Top Attack Map` | 51.3% · Bind |
| Most defense-sided | `Low Attack Map Win %` | `#5B78E5` | `Most Defense Maps` | 49.3% · Ascent, Haven, Sunset |
| Spread, best to worst | `Spread Pts` | `#F2F2F2` | `Balance Text` | 2.0 pts · very balanced pool |

### Header, pills, tabs
- **Title:** text box, `Map balance: attack vs defense`, Segoe UI Semibold 20, `#F2F2F2`. Format → Effects: Background off, Visual border off.
- **Subtitle:** text box, `VCT 2025–2026 · 2,859 pro maps · regulation rounds only`, Segoe UI 11, `#A6A6A6`, background and border off.
- **Season pills:** Slicer with `maps[season]` → Slicer settings → Style **Tile**, Selection → **Show "Select all" option** on.
  Make it wide and short (≈ 300 × 36) so the tiles sit in one row. Slicer header off.
  Values: background `#262626`, border `#3A3A3A`, rounded. (The newer **Button slicer** visual gives true pill shapes
  and different colors for the selected tile, if your version has it.)
- **Tabs:** Page navigator → Format → Button → Style:
  - State **Default**: Fill off, Text `#A6A6A6`, Border off.
  - State **Selected**: Fill off, Text `#F2F2F2` bold, Border on, `#F2F2F2` (or a 2 px white rectangle under it to fake an underline).
  - Under the tabs: Insert → Shapes → Line, `#3A3A3A`, full width.

### Main chart: diverging bars
1. Clustered bar chart: Y-axis `map`, X-axis `Diff vs 50%`. Sort by `Diff vs 50%` descending.
2. Bars → Colors → fx → Field value → `Attack Bar Color`.
3. X-axis: Range min `-0.015`, max `0.015` (±1.5 points). Gridlines off. Axis title off.
4. Analytics pane (magnifying-glass icon) → **X-axis constant line** → value `0`, color `#6B6B6B`. This is the 50% line.
5. **Data labels on → Value → field `Attack Win %`**. The bar length shows distance from 50%, but the label shows the real %
   (51.3%, not +1.3%). (In older versions without this option, labels show +1.3%, which is also fine.)
6. Title: `Points away from 50% (attack round win rate)`.
7. **Legend:** a color legend can't be used together with fx colors, so make one with a text box:
   type `■ Defense-sided   ■ Attack-sided`, color the first ■ `#5B78E5` and the second `#E07B39`, rest `#A6A6A6`, size 9.
   Put it under the chart title. Background and border off.

### Biggest moves table
1. Table: `map`, `Move Text`, `Change Pts`.
2. Filters pane → `map` → Filter type **Top N** → Show items **Top 5** → By value: `Abs Change` → Apply.
   (Top N by the absolute change = the 5 biggest moves, up or down.)
3. Sort by `Change Pts` ascending (drops first, then gains).
4. Cell elements → `Change Pts` → Font color → fx → Field value → `Change Color`.
5. Style presets **None** · Grid: horizontal lines on, `#3A3A3A` · values font `#F2F2F2` 10.
   Rename columns in the visual: `Map`, `2025 → 2026`, `Change`.
6. Title: `Biggest moves, 2025 → 2026`.

### Insight box with an orange bar
- Text box (background off, border off), `#BDBDBD`, 10–11 pt:
  *Key insight: no map strays more than 1.3 points from 50%. The real change is between seasons: Corrode swung 4.2 points toward defense.*
- Insert → Shapes → Rectangle, 4 px wide, same height, fill `#E07B39`, border off, placed just left of the text box.
  (Text boxes can't have a one-sided border, so a thin rectangle fakes it.)

### Source line
Text box at the bottom, `#8C8C8C`, 9 pt:
*Source: Kaggle VCT 2021–2026 (VLR.gg). 1 map without side data excluded. Overtime excluded.*

### Layout (x, y, w, h)
| Element | x | y | w | h |
|---|---|---|---|---|
| Title | 20 | 12 | 700 | 36 |
| Subtitle | 20 | 46 | 700 | 24 |
| Season slicer | 940 | 16 | 320 | 40 |
| Page navigator | 20 | 82 | 360 | 32 |
| Line under tabs | 20 | 118 | 1240 | 2 |
| KPI cards | 20 / 332 / 644 / 956 | 136 | 304 | 96 |
| Main chart | 20 | 248 | 728 | 404 |
| Legend text box | 32 | 280 | 300 | 22 |
| Biggest moves table | 764 | 248 | 496 | 200 |
| Orange bar | 764 | 464 | 4 | 80 |
| Insight text box | 776 | 464 | 484 | 80 |
| Source line | 20 | 672 | 1240 | 28 |

---

## 16. Docker (running the database in a container)

### What Docker is
Docker runs a program in a **container**: a small, sealed box that holds the program and everything it needs.
A container starts from an **image** (a frozen recipe). Here the image is `postgres:16`, the official PostgreSQL 16 package.
You don't install Postgres on Windows; Docker downloads the image and runs it in its own box.

### Why we use it
- **Reproducible:** anyone with Docker can recreate your exact database with `docker compose up`. "Works on my machine" stops being a problem.
- **Clean:** the database lives in a container you can wipe and rebuild in seconds (`docker compose down -v`).
- **Later phases need it anyway:** dbt, CI (GitHub Actions) and cloud tools all assume you can start a database from a file.

### Why not the alternatives
| Option | Why not (for this project) |
|---|---|
| Keep the Windows Postgres install | Works, but nobody else can reproduce your setup from the repo. |
| Virtual machine | Much heavier and slower than a container. |
| A cloud database now | Costs money, needs accounts, and is not needed for 60k rows. |
| Docker for everything (Python too) | More than needed today. We containerize only the database. |

(Your Windows Postgres can stay installed. We use a different port, so they don't clash.)

### The files
| File | Job |
|---|---|
| `docker-compose.yml` | Describes the database container: image, password, port, storage, folders it can see. |
| `.env.example` → `.env` | Settings (user, password, db name, port). `.env` is git-ignored so your password never reaches GitHub. |
| `sql/2_load_data_docker.sql` | Same as file 2, but with paths as the container sees them (`/data/...`). |
| `scripts/run_pipeline.ps1` | Starts the container, waits until it's ready, then runs files 1, 2 (docker), 3, 4 and 6 in order. |

### The key ideas in `docker-compose.yml`
- **`ports: "5433:5432"`**: `host:container`. Postgres listens on 5432 inside the container; we expose it on 5433 on your laptop.
  Your Windows Postgres already uses 5432, so two programs can't share it.
- **`volumes`** (three kinds):
  - `pgdata:/var/lib/postgresql/data`: a **named volume**. Postgres stores its files here, so data **survives** `docker compose down`.
    Only `docker compose down -v` deletes it.
  - `./data:/data:ro` and `./sql:/sql:ro`: **bind mounts**: your project folders, shown inside the container. `:ro` = read-only.
- **`healthcheck`**: runs `pg_isready` every few seconds. "Healthy" means Postgres is ready, so scripts don't start too early.
- **`${POSTGRES_USER}` etc.** are filled from the `.env` file.

### Why a second load file (`2_load_data_docker.sql`)?
`\copy` reads files from the machine where **psql runs**. With `docker compose exec ... psql`, psql runs *inside the container*,
where your D: drive doesn't exist, but `/data` does (the bind mount). So only the paths change: `D:/Data_Project/Valorant/data/...` → `/data/...`.

### Commands (PowerShell, from the project folder)
| Command | What it does |
|---|---|
| `Copy-Item .env.example .env` | create your settings file (then edit the password) |
| `docker compose up -d` | start the container in the background (`-d` = detached) |
| `docker compose ps` | is it running / healthy? |
| `docker compose logs db` | read the database's log (first place to look for errors) |
| `docker compose exec db psql -U postgres -d valorant` | open a psql prompt inside the container |
| `docker compose exec -T db psql -U postgres -d valorant -f /sql/3_check_data.sql` | run one SQL file (`-T` = no interactive terminal) |
| `.\scripts\run_pipeline.ps1` | the whole pipeline in one go |
| `docker compose down` | stop and remove the container (data kept in the volume) |
| `docker compose down -v` | same, **and delete the data** (a full reset) |

### Connecting your tools
pgAdmin / Power BI: server `localhost`, **port 5433**, database `valorant`, user `postgres`, the password from `.env`.
(In Power BI, enter the server as `localhost:5433`.) Power BI keeps working with its imported data, and you only need this to refresh it.

### Check it worked
Row counts after the pipeline: raw 2,865 / 119,421 / 5,704 and clean 2,860 / 28,600 / 28,520 / 2,724 (map_first_kills).
Same numbers as the local run = the Docker pipeline is correct.

### Explain it back (say these out loud without notes)
1. What's the difference between an image and a container?
2. Why does data survive `docker compose down` but not `down -v`?
3. Why do we use port 5433 instead of 5432?
4. Why did the load file need different paths?
5. What does the healthcheck do, and why does the script wait for it?

---

## 17. Python loader (`scripts/load_data.py`)

### What it is
A ~100-line Python script that does the same job as `sql/2_load_data_docker.sql`: read the 6 CSV files and put them into the 3 raw tables.
The difference is that it's **Python**, so it can check its own work, give clear errors, and be reused by later phases (an API loader, tests, CI).

### Why Python and not just `\copy`?
| | `\copy` (SQL file) | Python script |
|---|---|---|
| Speed | Fast (about 3 seconds) | Slower (about 45 seconds for 120k rows). That's fine for this size. |
| Checks | None built in | Compares rows read vs rows loaded, per file |
| All-or-nothing | Stops at the first error, but earlier files stay loaded | One transaction: any error rolls everything back |
| Needs psql | Yes | No, just Python |
| Reusable later | No | Yes: the same pattern loads API data, runs in CI, etc. |

Honest note: for 120k rows `\copy` is simpler and faster. We keep both on purpose: the SQL file is the fast baseline,
and the Python script is where you learn ingestion. The two are proven to give **byte-identical tables** (see "How it was checked").

### The tools
| Tool | What it is | Why |
|---|---|---|
| **pandas** | Python's table library. `pd.read_csv` loads a CSV into a **DataFrame** (a table in memory). | The standard tool for reading and reshaping data in Python. |
| **SQLAlchemy** | A library that connects Python to databases and builds connections safely. | Works with many databases, so the same code later works for Snowflake. |
| **psycopg2** | The driver that actually talks to PostgreSQL. SQLAlchemy uses it underneath. | Needed by SQLAlchemy for Postgres. |
| **python-dotenv** | Reads your `.env` file into settings. | Keeps the password out of the code and out of GitHub. |

### One-time setup (PowerShell, in the project folder)
```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
```
- A **virtual environment** (`.venv`) is a private folder of Python packages for this project only. It stops projects from
  breaking each other's package versions. It's git-ignored; `requirements.txt` is what lets anyone rebuild it.
- If `Activate.ps1` is blocked: `Set-ExecutionPolicy -Scope Process Bypass`, then try again.
- Prompt shows `(.venv)` when it's active.

### Run it
```powershell
docker compose up -d            # the database must be running
python scripts/load_data.py
```
Expected output: one line per file (`read N loaded N OK`), then `Totals: map_scores 2865, player_stats 119421, team_agents 5704`.
Then run `3_check_data.sql` and `4_clean_data.sql` as before, or run everything with `.\scripts\run_pipeline.ps1 -PythonLoader`.

### How the script works, piece by piece
1. **`setting()`**: reads a setting from the environment (python-dotenv put your `.env` there). Missing → clear message, not a crash.
2. **`make_engine()`**: builds the database address. `URL.create(...)` handles special characters in passwords (`@`, `#`),
   which break if you glue a connection string together by hand.
3. **`table_columns()`**: asks the database for the column names of the raw table (`information_schema.columns`).
   The database is the single source of truth, so the script never has its own copy of the names.
4. **`read_csv()`**:
   - `dtype=str` keeps every value as text, matching the raw tables. Without it pandas guesses types and turns `'4.0'` or a `'%'` value into something else,
     which would quietly break the clean layer's logic.
   - `keep_default_na=False` stops pandas from turning real text such as "NA" into "missing".
   - The CSV headers are the original hard names; the raw tables use our simple names. Both are in the same **order**,
     so it renames by position. (`\copy` ignored the header names the same way.)
   - Empty cells become `NULL` (`replace({"": None})`), same as `\copy` in CSV mode.
5. **`with engine.begin() as conn:`**: one **transaction**. Everything inside either commits together at the end, or rolls back together on any error.
6. **`TRUNCATE`** first, so running twice doesn't load twice (**idempotent**, same reason as file 2).
7. **`df.to_sql(..., if_exists="append", method="multi", chunksize=2000)`**: pandas writes the DataFrame into the table, 2,000 rows per INSERT
   (much faster than one row at a time).
8. **Row check:** count before and after the load; if `loaded != read`, raise an error. This catches silent data loss.

### How it was checked
- Loaded all 6 files; row counts matched exactly (2,865 / 119,421 / 5,704).
- Computed an **md5 fingerprint** of every row of every table after the `\copy` load and after the Python load.
  The fingerprints were **identical**, so Python loads the same data as `\copy`, value for value, NULL for NULL.
- Failure test: pointed the script at a folder with only one of the six files. It stopped with `FileNotFoundError`,
  and the tables were **unchanged afterwards** (the rollback worked).

### Explain it back (say these out loud without notes)
1. Why `dtype=str`? What would go wrong without it?
2. What's a transaction, and what happened to the tables when a file was missing?
3. Why does the script ask the database for column names instead of listing them itself?
4. Why does the script load slower than `\copy`, and why is that acceptable here?
5. What's a virtual environment, and what is `requirements.txt` for?
6. Why is the password in `.env` and not in the script?

### Retype from memory (practice)
Close the file and write, in a scratch file, the 5 lines that read a CSV as text, rename its columns and write it into a table.
Then compare with `read_csv()` and the `to_sql` call. Only the idea matters, not the exact syntax.


---

## 18. Star schema and window functions (files 7 and 8)

### Star schema in one paragraph
Split the data into **fact tables** (events you count: a team played a map, a team picked an agent) and **dimension tables**
(the descriptive things: teams, maps, agents, tournaments, matches). Facts hold numbers and **keys** (ids); dimensions hold the names.
Draw a fact in the middle with dimensions around it and it looks like a star.

```
                dim_tournament
                      |
dim_team ---- fact_map_result ---- dim_map          fact_agent_pick ---- dim_agent
(as team AND          |                             (links to dim_team, dim_map, dim_match)
 as opponent)     dim_match
```

### Why bother when the clean tables already work?
- Each name is stored once, not repeated thousands of times.
- Every question has the same shape: one fact table joined to a few dimensions.
- Power BI relationships, dbt models and Snowflake all expect this shape.
- It's a standard interview topic.
- **Honest note:** 60k rows don't *need* a star schema. It's here to learn the modelling and be able to explain it.

### Why not the alternatives
| Option | Why not |
|---|---|
| Keep only the flat `clean` tables | Fine for this size, but shows no modelling skill and has no clean path to Power BI relationships. |
| Snowflake schema (dimensions split into sub-dimensions) | More joins for no benefit at this size. |
| One big table (OBT) | Repeats names everywhere; that's exactly what we're avoiding. |
| The 9-table star schema from version 1 | Too much to hold in your head. This one has 5 dimensions + 3 facts. |

### The tables
| Table | One row means | Rows |
|---|---|---|
| `dim_tournament` | a tournament (with its season) | 30 |
| `dim_match` | a match (a series between two teams) | 1,120 |
| `dim_map` | a map | 13 |
| `dim_team` | a team | 67 |
| `dim_agent` | an agent | 29 |
| `fact_map_result` | **a team on a map it played** (2 rows per map) | 5,720 |
| `fact_agent_pick` | **an agent picked by a team on a map** (5 rows per team-map) | 28,520 |
| `fact_first_kills` | **a team on a map that has player stats**, with its first kills, the opponent's and the lead (added in section 19) | 5,448 |

### The 7 ideas in file 7
1. **Grain**: decide what one fact row means *before anything else*. Wrong grain = wrong numbers.
2. **Primary key**: identifies a row. `GENERATED ALWAYS AS IDENTITY` makes the database number the rows (a **surrogate key**).
3. **Foreign key** (`REFERENCES`): a column that must match a key in another table. The database refuses orphans, so
   **a successful load proves every link is valid**.
4. **`UNIQUE` / `CHECK`**: rules the database enforces (`won` can only be 0 or 1; a team appears once per map).
5. **Two rows per map**: `UNION ALL` turns each map row into one row per team (team_a's view, then team_b's view).
   That's why `dim_team` is joined **twice** in the load: once as the team, once as the opponent.
6. **`map_played_id`**: the same number on both rows of a map, so a map can be put back together.
7. **Reconciliation**: the star schema reproduces Q1's attack win % per map exactly (Bind 51.3 ... Haven 49.3).
   If a new model doesn't match the old answer, the new model is wrong.

### Design decisions (and why)
- **No player table yet.** `clean.player_stats` stays as it is; a `dim_player` + `fact_player_map` is a later, optional step.
- **`fact_agent_pick` holds dimension keys, not a link to `fact_map_result`.** Standard star design: facts connect to dimensions, not to each other.
- **No `dim_season`.** Season is a column of `dim_tournament` (a tournament belongs to one season).
- **No indexes yet.** 60k rows are instant; indexes on the foreign keys are the first thing to add if the data grows.

### Window functions (file 8)
**GROUP BY squashes rows; a window function adds a calculation but keeps every row.**
```
function(...) OVER (PARTITION BY a  ORDER BY b)
                     restart per a   order inside the group
```
| Query | Function | Question answered | Result to check |
|---|---|---|---|
| W1 | `RANK() OVER (PARTITION BY season ORDER BY win_pct DESC)` | Top 5 teams per season (≥ 25 maps) | 2025: G2 69.0%, Paper Rex 65.5%. 2026: T1 61.9%, G2 61.5% |
| W2 | `LAG(attack_pct) OVER (PARTITION BY map ORDER BY season)` | Attack win % change 2025 → 2026 | Corrode −4.2 ... Sunset +2.0 (same as Power BI) |
| W3 | `SUM(picks) OVER ()` and `SUM(...) OVER (ORDER BY ...)` | Share of picks and running (cumulative) share | Omen 12.8%; the top 6 agents are 51% of all picks |
| W4 | `ROW_NUMBER() OVER (PARTITION BY map ORDER BY picks DESC)` | Top 3 agents per map with pick and win rate | Omen is #1 on Ascent, Corrode, Haven, Lotus, Sunset |
| W5 | `NTILE(4) OVER (ORDER BY win_pct DESC)` | Split 2026 teams into 4 tiers | 12 teams per tier; T1 top, PCIFIC bottom (21.1%) |

Things worth knowing (interview material):
- **RANK vs DENSE_RANK vs ROW_NUMBER**: ties give 1,2,2,4 / 1,2,2,3 / 1,2,3,4. W1 shows it live: two teams tie at 60.7% in 2026 (both rank 4),
  and the next rank would be 6.
- **You can't filter on a window result in the same query's `WHERE`**, because windows run after WHERE. Wrap the query in a CTE and filter outside (W1, W4).
- **`PARTITION BY` is "GROUP BY without squashing"**; `OVER ()` with nothing in it means "the whole result".
- **`LAG` gives NULL on the first row of each group**, so W2 filters those out (maps in only one season).
- **Why no "running win rate over time"?** The dataset has no match dates, and file order isn't a trustworthy timeline.
  It's a data limit, and saying so is better than faking an order.

### Data checks that passed while building this
- Every team-map in `team_agents` (5,704 of them) matches exactly one map in `clean.maps`, and its `won` flag agrees with the map's winner in **all 5,704**.
  (Two independent source files agreeing is good evidence both are right.)
- `fact_map_result` has 5,720 team-maps but `fact_agent_pick` covers only 5,704: **16 team-maps have no agent data** (see DQ12).

### Explain it back (say these out loud without notes)
1. What's the difference between a fact table and a dimension table? Give one example of each from this project.
2. What is the grain of `fact_map_result`, and why does it have 2 rows per map?
3. What does a foreign key guarantee? How did a successful load prove all the links were valid?
4. Why is `dim_team` joined twice when loading `fact_map_result`?
5. How does a window function differ from `GROUP BY`?
6. In W1, why do two teams share rank 4 and why is there no rank 5?
7. Why does W1 wrap the ranking in a CTE before filtering `season_rank <= 5`?
8. Why did we check that the star schema gives the same attack win % as before?

### Retype from memory (practice)
Without looking, write a query that returns each map's attack win % with `LAG` showing the previous season's value.
Then do the "top 3 per group" pattern with `ROW_NUMBER` for any other column (for example, top 3 teams per season by maps won).


---

## 19. Power BI on the star schema (real relationships)

### Why do this?
Version 1 of the dashboard had 4 separate tables with no links. Each page had its own season slicer on its own table,
and the pages could never filter each other. With the star schema:
- **One season slicer** can filter every page (the season lives in `dim_tournament`).
- You can add a **tournament**, **team** or **map** slicer once, and every visual that can use it, does.
- The model has the same shape as in dbt, Snowflake and every Power BI course. Interviewers recognize it.

### What a relationship is
A relationship says "this column in table A matches this column in table B", so a filter on B also filters A.
- **Many-to-one (`*:1`)**: many fact rows point to one dimension row (many results for one team).
- **Filter direction: single.** A filter flows from the **dimension (the "one" side) down to the fact (the "many" side)**: pick a map → only that map's rows.
  It never flows back up. Keep it single. Two-way filters cause ambiguity and slow reports.
- **Chain:** `dim_tournament → dim_match → fact`. Picking a season filters tournaments, then matches, then the facts.
- **Facts never connect to each other.** All three facts connect only to dimensions. Shared dimensions (map, team, match) are what let one slicer filter several facts.

### The role-playing dimension (team and opponent)
`fact_map_result` has two team columns: `team_key` and `opponent_key`. Both point to `dim_team`.
Power BI allows only **one active** relationship between two tables, so `team_key` is active and `opponent_key` is **inactive** (a dotted line).
Inactive means "exists, but isn't used unless a measure asks with `USERELATIONSHIP`". We don't need the opponent side for the dashboard,
but keeping it is correct modelling: "dim_team plays two roles".

### The 12 relationships (Model view)
| From (many side) | To (one side) | Active |
|---|---|---|
| `fact_map_result[map_key]` | `dim_map[map_key]` | yes |
| `fact_map_result[match_key]` | `dim_match[match_key]` | yes |
| `fact_map_result[team_key]` | `dim_team[team_key]` | yes |
| `fact_map_result[opponent_key]` | `dim_team[team_key]` | **no** |
| `fact_agent_pick[map_key]` | `dim_map[map_key]` | yes |
| `fact_agent_pick[match_key]` | `dim_match[match_key]` | yes |
| `fact_agent_pick[team_key]` | `dim_team[team_key]` | yes |
| `fact_agent_pick[agent_key]` | `dim_agent[agent_key]` | yes |
| `fact_first_kills[map_key]` | `dim_map[map_key]` | yes |
| `fact_first_kills[match_key]` | `dim_match[match_key]` | yes |
| `fact_first_kills[team_key]` | `dim_team[team_key]` | yes |
| `dim_match[tournament_key]` | `dim_tournament[tournament_key]` | yes |

All are `*:1` with a single filter direction. The last row is the chain link (`dim_tournament` is the "one" side).

### Step by step (first-timer version)

**Where you'll work:** the **Power BI Desktop** app (the program you built the dashboard in; not the Power BI website).
Quick map of the window:
- **Top ribbon:** tabs *File, Home, Insert, Modeling, View, Help*. Extra tabs such as *Measure tools* appear when you select something.
- **Left edge, 3 icons:** **Report view** (charts), **Table view** (grid of data), **Model view** (boxes and lines: the relationships).
- **Right side panes:** *Filters*, *Visualizations* (the field wells such as X-axis, Y-axis), *Data* (your tables and measures).
- **Power Query Editor:** a separate window that opens from *Transform data*. We only use it to change the connection, then close it.
Menu names vary slightly between Power BI versions. If a button is missing, look in the same ribbon tab or the `...` menu.

**Step 0. Back up the report and refresh the database.**
1. Close Power BI Desktop (save if it asks).
2. Open **File Explorer** → `D:\Data_Project\Valorant\powerbi`. The backup is **not created automatically**; you make it yourself.
3. Click `valorant_dashboard.pbix` → **Ctrl + C**, then **Ctrl + V**. A copy appears, named `valorant_dashboard - Copy.pbix`.
4. Right-click the copy → **Rename** → type `valorant_dashboard_v1_backup.pbix.bak` → Enter. Windows warns that changing the extension may make the file unusable: click **Yes**.
   - If the rename gives `...pbix.bak.pbix`, Windows is hiding extensions. In File Explorer: **View → Show → File name extensions**, then rename again.
   - `.bak` files are git-ignored. To restore later: rename it back to end in `.pbix`.
5. Open **Docker Desktop** and wait for "Engine running". In PowerShell, in the project folder, run `.\scripts\run_pipeline.ps1`. The last table printed should list 8 rows, ending with `fact_first_kills | 5448`.

**Step 1. Point the report at the Docker database (port 5433).**
1. Double-click `valorant_dashboard.pbix` to open it in Power BI Desktop.
2. **Home** tab → find the **Transform data** button (a table with a pencil) → click the small **▾ arrow** under or beside it → **Data source settings**.
3. In the dialog, under *Data sources in current file*, click the PostgreSQL entry (it shows `localhost` and the database name).
4. Click **Change Source...** at the bottom. Set **Server** to `localhost:5433` and **Database** to `valorant` (lowercase) → **OK**.
5. Click **Edit Permissions...** → under *Credentials* click **Edit...** → choose the **Database** tab → User name `postgres`, Password = the one in your `.env` file → **Save** → **OK**.
   - If the connection fails with an encryption or SSL error, tick off **Encrypt connections** in this dialog and try again. The local Docker database has no SSL.
6. **Close** the dialog. A yellow bar may appear: *"There are pending changes in your queries"* → click **Apply changes**. Accept any "unencrypted connection" prompt (it's your own laptop).
7. **Home → Refresh**. Page 1 should look unchanged: same 13 maps, Bind 51.3%.
   (The old `clean` tables exist in the Docker database too, with identical data. That's why nothing changes yet.)

**Step 2. Load the 8 new tables.**
1. **Home → Get data ▾ → More... →** type `PostgreSQL` in the search box → **PostgreSQL database → Connect**.
2. Server `localhost:5433`, Database `valorant`, Data Connectivity mode **Import** → **OK**. (It may ask for credentials once; use the same user and password.)
3. In the **Navigator** window, expand `valorant` → `star`. Tick all 8: `dim_agent`, `dim_map`, `dim_match`, `dim_team`, `dim_tournament`, `fact_agent_pick`, `fact_first_kills`, `fact_map_result`. Click **Load**.
4. In the **Data pane** (right side), the new tables will have names like `star dim_map`. **Right-click each → Rename** and remove the `star` part, so they read `dim_map`, `fact_map_result`, etc. Do this **before** writing any measures (see I8).

**Step 3. Build the relationships.**
1. Click the **Model view** icon (3rd icon on the left edge). You'll see one box per table.
2. **Home → Manage relationships.** Power BI may have guessed some. Compare each with the table below, and **Delete** any that aren't in it.
3. Click **New relationship**. In the dialog:
   - top table: pick the **fact** table, then click its key column (it highlights);
   - bottom table: pick the **dimension** table, then click the matching column;
   - **Cardinality:** `Many to one (*:1)` · **Cross-filter direction:** `Single` · tick **Make this relationship active** (untick only for the opponent row) → **Save**.
4. Repeat for all 12 rows:

| Fact / many side (top) | Dimension / one side (bottom) | Active |
|---|---|---|
| `fact_map_result[map_key]` | `dim_map[map_key]` | yes |
| `fact_map_result[match_key]` | `dim_match[match_key]` | yes |
| `fact_map_result[team_key]` | `dim_team[team_key]` | yes |
| `fact_map_result[opponent_key]` | `dim_team[team_key]` | **no (untick)** |
| `fact_agent_pick[map_key]` | `dim_map[map_key]` | yes |
| `fact_agent_pick[match_key]` | `dim_match[match_key]` | yes |
| `fact_agent_pick[team_key]` | `dim_team[team_key]` | yes |
| `fact_agent_pick[agent_key]` | `dim_agent[agent_key]` | yes |
| `fact_first_kills[map_key]` | `dim_map[map_key]` | yes |
| `fact_first_kills[match_key]` | `dim_match[match_key]` | yes |
| `fact_first_kills[team_key]` | `dim_team[team_key]` | yes |
| `dim_match[tournament_key]` | `dim_tournament[tournament_key]` | yes |

   The last row is a dimension chained to a dimension. It should show `Many to one (*:1)` with `dim_match` on the many side.
5. Close the dialog. In the diagram, drag the boxes so the dimensions are on top and the facts below. You should see lines from each fact up to its dimensions, and one **dotted** line (the inactive opponent link).
6. **Hide the key columns** so nobody drops an id into a chart: click a table box, then **Ctrl + click** its `*_key` columns (and `map_played_id`) → in the **Properties** pane on the right set **Is hidden** to Yes (or right-click → *Hide in report view*).

**Step 4. Move your measures, then create or replace them.**
1. **Report view** (1st icon). In the Data pane, expand the `maps` table: your measures have a small calculator icon.
2. Click a measure → the **Measure tools** tab appears in the ribbon → set **Home table** to `fact_map_result`. Do this for every page 1 measure. (If Ctrl + click multi-select works in your version, do them together.)
   Reason: deleting `maps` later would delete any measure still living in it.
3. For each formula below: **if the measure already exists, click it and replace the formula in the formula bar; if it doesn't, click the table `fact_map_result` → Home → New measure and type it.** To replace: click into the formula bar, **Ctrl + A**, paste, press **Enter**.
   Errors in other measures while you're halfway through are normal; they clear once everything is rewritten.

```DAX
Attack Win % =
DIVIDE(
    SUM(fact_map_result[attack_rounds_won]),
    SUM(fact_map_result[attack_rounds_won]) + SUM(fact_map_result[defense_rounds_won])
)

Maps Played = DISTINCTCOUNT(fact_map_result[map_played_id])

Maps Analysed =
CALCULATE(
    DISTINCTCOUNT(fact_map_result[map_played_id]),
    FILTER(fact_map_result, fact_map_result[attack_rounds_won] + fact_map_result[defense_rounds_won] > 0)
)

Overtime Maps % =
DIVIDE(
    CALCULATE(DISTINCTCOUNT(fact_map_result[map_played_id]), fact_map_result[overtime_rounds_won] > 0),
    [Maps Played]
)

Map Pool Text = DISTINCTCOUNT(fact_map_result[map_key]) & " map pool"

Top Attack Map =
VAR per_map = ADDCOLUMNS(VALUES(dim_map[map_name]), "win", [Attack Win %])
RETURN MAXX(TOPN(1, per_map, [win], DESC), dim_map[map_name])

Top Attack Map Win % = MAXX(VALUES(dim_map[map_name]), [Attack Win %])

Low Attack Map Win % = MINX(VALUES(dim_map[map_name]), [Attack Win %])

Most Defense Maps =
VAR per_map = ADDCOLUMNS(VALUES(dim_map[map_name]), "win", ROUND([Attack Win %], 3))
VAR low = MINX(per_map, [win])
RETURN CONCATENATEX(FILTER(per_map, [win] = low), dim_map[map_name], ", ", dim_map[map_name], ASC)

Spread Pts = ([Top Attack Map Win %] - [Low Attack Map Win %]) * 100

Balance Text = IF([Spread Pts] <= 3, "very balanced pool", "some maps lean hard")

Diff vs 50% = [Attack Win %] - 0.5

Attack Bar Color = IF([Attack Win %] >= 0.5, "#E07B39", "#5B78E5")

Attack Win % 2025 = CALCULATE([Attack Win %], dim_tournament[season] = 2025)

Attack Win % 2026 = CALCULATE([Attack Win %], dim_tournament[season] = 2026)

Change 25 to 26 =
IF(
    NOT ISBLANK([Attack Win % 2025]) && NOT ISBLANK([Attack Win % 2026]),
    [Attack Win % 2026] - [Attack Win % 2025]
)

Change Color = IF([Change 25 to 26] >= 0, "#E07B39", "#5B78E5")

Move Text = FORMAT([Attack Win % 2025] * 100, "0.0") & " → " & FORMAT([Attack Win % 2026] * 100, "0.0")

Change Pts = [Change 25 to 26] * 100

Abs Change = ABS([Change 25 to 26])
```
   Formats (click the measure → Measure tools → Format): `Attack Win %`, `Overtime Maps %`, `Top Attack Map Win %`, `Low Attack Map Win %` = Percentage, 1 decimal ·
   `Maps Played`, `Maps Analysed` = Whole number with thousands separator · `Spread Pts` = Custom `0.0" pts"` ·
   `Diff vs 50%` and `Change 25 to 26` = Custom `+0.0%;-0.0%;0.0%` · `Change Pts` = Custom `+0.0;-0.0;0.0`.

   What changed and why:
   - `Attack Win %` is simpler: each fact row is one team's view, so summing attack rounds won over both teams' rows gives the same number as before.
   - `Maps Played` uses `DISTINCTCOUNT(map_played_id)` because each map now has **two rows**; `COUNTROWS` would double it (5,720).
   - `Maps Analysed` skips the one map with no side data, so it reads 2,859 (1,271 with 2025 selected, because that map is a 2025 map).
   - **A filter flows from dimension to fact, not back.** The season slicer filters the facts but not `dim_map`, so `DISTINCTCOUNT(dim_map[map_name])` would stay 13 for 2025.
     That's why `Map Pool Text` counts `map_key` **in the fact table**. Maps with no games return blank, and visuals drop blank rows.

**Step 5. Re-point page 1's visuals to the new fields.**
For each visual: click it, look at the **Visualizations** pane (field wells such as *Y-axis*), **drag the new field** from the Data pane into the well, then remove the old field with the **X** beside it.

| Visual | Old field | New field |
|---|---|---|
| Season slicer | `maps[season]` | `dim_tournament[season]` |
| Main bar chart, Y-axis | `maps[map]` | `dim_map[map_name]` |
| "Biggest moves" table, map column (if you built it) | `maps[map]` | `dim_map[map_name]` |
| KPI cards | measure names stay the same | nothing to change |

Check page 1 against the table in "Check against SQL" below. When it matches, **delete the `maps` table**: Data pane → right-click `maps` → **Delete from model**.
If Power BI says something depends on it, a visual or measure still uses it; fix that first.

**Step 6. Page 2: first-kill measures and visuals.**
Click the `fact_first_kills` table → **Home → New measure** for each:
```DAX
Maps With Leader =
CALCULATE(COUNTROWS(fact_first_kills), fact_first_kills[first_kill_status] = "More first kills")

Leader Won Maps =
CALCULATE(COUNTROWS(fact_first_kills),
          fact_first_kills[first_kill_status] = "More first kills",
          fact_first_kills[won] = 1)

Leader Lost Maps = [Maps With Leader] - [Leader Won Maps]

Tied Maps =
CALCULATE(DISTINCTCOUNT(fact_first_kills[map_played_id]), fact_first_kills[first_kill_status] = "Tied")

More FK Win % = DIVIDE([Leader Won Maps], [Maps With Leader])
```
Format `More FK Win %` as Percentage, 1 decimal. Then on page 2:

| Visual | Change |
|---|---|
| Card (73.3%) | drag in the new `More FK Win %` and remove the old one |
| Column chart | X-axis `fact_first_kills[first_kill_lead]` (click its ▾ → **Don't summarize**), filter it to 1–10 in the Filters pane, Y-axis `More FK Win %` |
| Donut | delete it. Add a **100% stacked bar chart** and drop `Leader Won Maps`, `Leader Lost Maps`, `Tied Maps` into **X-axis** (a donut needs one category field, and these are three measures) |
| Season slicer | `dim_tournament[season]` |

When page 2 matches the check table, delete the old `map_first_kills` table the same way as `maps`.

Why the measures filter on `first_kill_status` and not on `first_kill_lead > 0`: the column chart already uses `first_kill_lead` as its axis.
`CALCULATE` **replaces** any filter on the same column, so that filter would cancel the axis value, and every bar would show 73.3%.
A filter on a different column leaves the axis alone.

**Step 7. One season slicer for both pages.**
Both pages' slicers must use `dim_tournament[season]`. Click one → **View** tab → **Sync slicers** → in the pane that opens, tick **Sync** for both pages (and **Visible** for both).
Now choosing 2026 on page 1 also filters page 2.

**Step 8. Try what the new model allows (the payoff).**
- Page 1: add a **Slicer** with `dim_tournament[tournament]` (Format → Slicer settings → Style **Dropdown**). Pick *Valorant Champions 2025*: 88 maps, attack 48.9%.
- Page 2: add a **Slicer** with `dim_team[team_name]`. Pick *Paper Rex*: 78.4% of maps won when they get more first kills (102 maps). G2 Esports: 78.5% (107).
- **Don't use a team slicer on page 1.** See the pitfall below.

**Step 9. Save and commit.** Ctrl + S in Power BI. Then in PowerShell: `git add .`, `git commit -m "Migrate Power BI to star schema"`, `git push`.

### Check against SQL (always)
| Slicer | Page 1 cards: Maps analysed · Attack win % · Most attack-sided · Most defense-sided | Page 2: leader won · lost · tied · win % |
|---|---|---|
| none | 2,859 · 50.0% · Bind 51.3 · Haven 49.3 (2.0 pts spread) | 1,825 · 664 · 235 · 73.3% |
| 2025 | 1,271 · 49.9% · Bind 52.0 · Sunset 48.1 (3.9 pts) | 789 · 287 · 100 · 73.3% |
| 2026 | 1,588 · 50.1% · Split 51.1 · Corrode 47.6 (3.5 pts) | 1,036 · 377 · 135 · 73.3% |

Overtime Maps %: 10.9% (all), 11.4% (2025), 10.5% (2026). Haven, Ascent and Sunset tie at 49.3% overall, so the defense card lists all three.
Column chart by lead (all seasons), % and maps: +1 54.5 (321), +2 63.1 (447), +3 70.7 (317), +4 72.5 (389), +5 82.4 (227),
+6 78.0 (273), +7 88.7 (142), +8 87.3 (142), +9 94.6 (93), +10 83.3 (60).
The "Change" table is unaffected by the slicer (Corrode −4.2 ... Sunset +2.0).

### Pitfall: a team slicer changes what `Attack Win %` MEANS
With no team selected it is the map's attack round win rate (both teams' rows included). With one team selected, the measure becomes
"the share of *that team's* round wins that came on attack", which is a different thing and not a team's attack win rate
(that would need attack rounds *played*, which we don't have). So `Attack Win %` is a **map-level measure**: use map, tournament and season slicers with it.
`More FK Win %` works with a team slicer because it's a per-team-map question. Lesson: **the same measure can change meaning when a new filter reaches it.**
When you add a slicer, re-read your measure and ask what it counts.

### Page 3 (later): agent meta, on `fact_agent_pick`
```DAX
Agent Win %  = AVERAGE(fact_agent_pick[won])
Times Picked = COUNTROWS(fact_agent_pick)
Pick Rate %  = DIVIDE(COUNTROWS(fact_agent_pick),
                      CALCULATE(COUNTROWS(fact_agent_pick), ALL(dim_agent[agent_name])) / 5)
```
Scatter chart: Values = `dim_agent[agent_name]`, X = `Pick Rate %`, Y = `Agent Win %`. Same logic as section 13, but on the star schema.

### Explain it back (say these out loud without notes)
1. Why are relationships `many-to-one` with a single filter direction, and which way does the filter flow?
2. Why do the three fact tables not connect to each other?
3. What is a role-playing dimension? Why is one of the two `dim_team` relationships inactive?
4. Why does `Maps Played` use `DISTINCTCOUNT(map_played_id)` and not `COUNTROWS`?
5. Why would `DISTINCTCOUNT(dim_map[map_name])` give 13 even with 2025 selected?
6. What does `CALCULATE` do to a filter on the same column, and how did that nearly break the column chart on page 2?
7. Why does `Attack Win %` mean something different with a team slicer?
8. What did we gain by moving to the star schema, in one sentence?

---

## 20. dbt (building the star schema as tested models)

### What it is
dbt ("data build tool") turns SQL `SELECT` files into tables, runs them in the right order, and tests them.
You write the *what* (a `select`); dbt does the `CREATE TABLE`, the ordering and the checks.
It does **not** load data, schedule runs or draw dashboards.

### Why do this when `7_star_schema.sql` already works?
Honest answer: for 60,000 rows it isn't needed. It is here because dbt is how many teams really build and test warehouse tables, and the project now shows it on a model you already understand.
What dbt adds over one big SQL file:
- **Dependencies are automatic.** `ref('dim_team')` tells dbt "build dim_team first". You never list the order.
- **Tests live next to the model** and run with one command (`dbt test`): 67 tests here.
- **Docs and lineage for free** (`dbt docs generate`): the graph in `docs/dbt_lineage.png`.
- **Each model is one small file**, so a change touches one file, not a 200-line script.

### Why not the alternatives
- *Keep only the SQL file:* works, but no tests-as-code, no lineage, order managed by hand.
- *Python scripts that run SQL:* possible, but you would rebuild ordering, tests and docs yourself.
- *Airflow or similar:* that is a scheduler, a different job. Not needed here.

### What was built (folder `valorant_dbt/`)
| File | What it is |
|---|---|
| `models/sources.yml` | declares the 3 existing `clean` tables dbt only reads (`maps`, `team_agents`, `player_stats`) |
| `models/marts/dim_*.sql` (5) | one model per dimension: `dim_tournament`, `dim_match`, `dim_map`, `dim_team`, `dim_agent` |
| `models/marts/fact_*.sql` (3) | `fact_map_result`, `fact_agent_pick`, `fact_first_kills` |
| `models/marts/schema.yml` | column tests: `unique`, `not_null`, `relationships` (foreign keys), `accepted_values` |
| `tests/*.sql` | custom tests: one row per team per map, and the two reconciliations from file 7 (row counts; first-kill leader 1,825 / 664 / 235) |

dbt builds everything into the schema **`dbt_star`**, next to the hand-built **`star`**. Both exist on purpose: `star` is the SQL-by-hand version, `dbt_star` is the dbt version, and `sql/9_compare_dbt_dims.sql` and `sql/10_compare_dbt_facts.sql` prove they hold identical rows (every `differing_rows` = 0).

### The ideas
1. **`source()`** = a table that already exists and that dbt only reads. **`ref()`** = another dbt model. Using `ref()` is what creates the lineage graph and the build order.
2. **Materialization `table`**: each model is stored as a real table (`{{ config(materialized='table') }}`). A `view` would store only the query. Tables are right here because Power BI reads them often and the data is small.
3. **Surrogate keys with `row_number()`.** File 7 let the database number rows (`IDENTITY`). In dbt a model is just a select, so `row_number() over (order by ...)` creates the key. Ordering by the natural columns makes the numbering repeatable.
4. **Tests replace constraints.** A `relationships` test does what a `REFERENCES` foreign key did in file 7: every fact key must exist in its dimension. The difference: dbt tests *report* a failure after the build, the database constraint *refuses* the row. Both are valid; say which you used.
5. **A test is a query that should return zero rows.** The custom tests in `tests/` are plain selects that return rows only when something is wrong.
6. **`profiles.yml` stays outside the repo** (`C:\Users\<you>\.dbt\`) because it holds the database password.

### Commands
```powershell
cd valorant_dbt
dbt debug          # checks the connection and config
dbt run            # builds the 8 tables in dbt_star
dbt test           # runs the 67 tests
dbt docs generate  # builds the docs site
dbt docs serve --port 8099   # opens it at http://localhost:8099 (port 8080 is blocked on some Windows PCs)
```
`.\scripts\run_pipeline.ps1` now runs `dbt run` and `dbt test` after the SQL files (skip with `-SkipDbt`).

### Honest limits (say these in an interview)
- dbt did not make the project faster or the data bigger. The point is tested, documented, repeatable models.
- The hand-built `star` schema and `dbt_star` hold the same data. Power BI still points at `star`; switching it to `dbt_star` is a later step.
- I did not use a staging layer, incremental models, snapshots or packages such as `dbt_utils`. The project has one small source and no need for them.

### Explain it back (say these out loud without notes)
1. What is the difference between `source()` and `ref()`, and what does `ref()` give you besides a table name?
2. Why is each model a `select` with no `CREATE TABLE`?
3. Why `table` and not `view` for these models?
4. How does a `relationships` test differ from a foreign key constraint?
5. How did you prove the dbt tables equal the hand-built ones?
6. What does dbt *not* do?
7. Why is `profiles.yml` not in the repo?
8. If a test fails, what do you do?  (Look at the failing rows: `dbt test --store-failures`, or run the test's query yourself.)

### Retype from memory (practice)
`dim_map.sql`: a `config`, a `row_number() over (order by map)` for the key, and a `select distinct map from {{ source('clean', 'maps') }}`.
