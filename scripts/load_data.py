"""
Load the 6 Kaggle CSV files into the raw tables (replaces sql/2_load_data.sql).

Run from the project folder, with the Docker database running:
    python scripts/load_data.py

What it does, in order:
  1. Reads the database settings from your .env file.
  2. Starts ONE transaction (all-or-nothing).
  3. Empties the 3 raw tables, so running it twice doesn't load everything twice.
  4. For each CSV: reads it, gives the columns the names of the raw table, loads it,
     and checks that rows read == rows loaded.
  5. Commits. If ANY step fails, everything is rolled back and the tables stay as they were.
"""
import logging
import os
import sys
from pathlib import Path

import pandas as pd
from dotenv import load_dotenv
from sqlalchemy import create_engine, text
from sqlalchemy.engine import URL

PROJECT_DIR = Path(__file__).resolve().parent.parent

# (CSV path inside the data folder, raw table). Same 6 files as sql/2_load_data.sql.
# 2025 and 2026 go into the SAME tables.
LOADS = [
    ("vct_2025/matches/maps_scores.csv",         "map_scores"),
    ("vct_2025/matches/overview.csv",            "player_stats"),
    ("vct_2025/agents/teams_picked_agents.csv",  "team_agents"),
    ("vct_2026/matches/maps_scores.csv",         "map_scores"),
    ("vct_2026/matches/overview.csv",            "player_stats"),
    ("vct_2026/agents/teams_picked_agents.csv",  "team_agents"),
]
TABLES = ["map_scores", "player_stats", "team_agents"]

log = logging.getLogger("load_data")


def setting(name, default=None):
    """Read one setting from the environment (.env was loaded into it). Stop with a clear message if missing."""
    if name in os.environ:
        return os.environ[name]
    if default is not None:
        return default
    sys.exit(f"Missing setting {name}. Copy .env.example to .env and fill it in.")


def make_engine():
    # URL.create builds the connection string safely, even if the password contains characters like @ or #.
    url = URL.create(
        "postgresql+psycopg2",
        username=setting("POSTGRES_USER"),
        password=setting("POSTGRES_PASSWORD"),
        host=setting("POSTGRES_HOST", "localhost"),
        port=int(setting("POSTGRES_PORT", "5433")),
        database=setting("POSTGRES_DB"),
    )
    return create_engine(url)


def table_columns(conn, table):
    """Column names of raw.<table>, in order. The database is the single source of truth for names."""
    rows = conn.execute(
        text("SELECT column_name FROM information_schema.columns "
             "WHERE table_schema = 'raw' AND table_name = :t ORDER BY ordinal_position"),
        {"t": table},
    )
    return [r[0] for r in rows]


def read_csv(path, columns):
    # dtype=str: keep every value as text, exactly like the raw tables (no pandas guessing: '4.0' stays '4.0').
    # keep_default_na=False: stops pandas from turning real text like "NA" into missing values.
    df = pd.read_csv(path, dtype=str, keep_default_na=False)
    if len(df.columns) != len(columns):
        raise ValueError(f"{path.name}: CSV has {len(df.columns)} columns, table has {len(columns)}")
    # The CSV headers are the original hard names; the raw tables use our simple names.
    # Both are in the same ORDER, so we rename by position (psql \copy did the same).
    df.columns = columns
    # An empty cell becomes NULL in the database (same as \copy with FORMAT csv).
    return df.replace({"": None})


def count_rows(conn, table):
    return conn.execute(text(f"SELECT COUNT(*) FROM raw.{table}")).scalar()


def main():
    logging.basicConfig(level=logging.INFO, format="%(asctime)s  %(message)s", datefmt="%H:%M:%S")
    load_dotenv(PROJECT_DIR / ".env")
    data_dir = Path(setting("DATA_DIR", str(PROJECT_DIR / "data")))
    if not data_dir.is_dir():
        sys.exit(f"Data folder not found: {data_dir}")

    engine = make_engine()
    # engine.begin() = one transaction: commit at the end, automatic rollback if an error is raised.
    with engine.begin() as conn:
        conn.execute(text("TRUNCATE raw.map_scores, raw.player_stats, raw.team_agents"))
        log.info("Emptied the 3 raw tables")

        for rel_path, table in LOADS:
            path = data_dir / rel_path
            if not path.is_file():
                raise FileNotFoundError(path)
            df = read_csv(path, table_columns(conn, table))
            before = count_rows(conn, table)
            df.to_sql(table, conn, schema="raw", if_exists="append", index=False,
                      method="multi", chunksize=2000)
            loaded = count_rows(conn, table) - before
            if loaded != len(df):
                raise RuntimeError(f"{rel_path}: read {len(df)} rows but loaded {loaded}")
            log.info("%-42s -> raw.%-13s read %6d  loaded %6d  OK", rel_path, table, len(df), loaded)

        log.info("Totals: " + ", ".join(f"{t} {count_rows(conn, t)}" for t in TABLES))
    log.info("Committed. Next: run sql/3_check_data.sql and sql/4_clean_data.sql")


if __name__ == "__main__":
    main()
