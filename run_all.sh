#!/usr/bin/env bash
# =====================================================================
# run_all.sh : rebuild the Group 2 real-estate database from scratch.
#
#   ./run_all.sh            drop + recreate DB, schema, data, images,
#                           tests, queries, and docs/WRITEUP.md
#   ./run_all.sh --regen    also regenerate data/*.csv and images first
#
# Settings (environment variables):
#   DB=realestate_g2        database name (it is DROPPED and recreated)
#   PGHOST/PGPORT/PGUSER    standard libpq connection settings, if needed
# =====================================================================
set -euo pipefail
cd "$(dirname "$0")"

DB="${DB:-realestate_g2}"

# --- find psql (Homebrew's postgresql@NN is not on PATH by default) ---
if ! command -v psql >/dev/null 2>&1; then
  for d in /opt/homebrew/opt/postgresql@{17,16,15,14}/bin \
           /usr/local/opt/postgresql@{17,16,15,14}/bin \
           /Applications/Postgres.app/Contents/Versions/latest/bin; do
    if [ -x "$d/psql" ]; then PATH="$d:$PATH"; break; fi
  done
fi
command -v psql >/dev/null 2>&1 || { echo "psql not found. Install PostgreSQL or add its bin/ to PATH." >&2; exit 1; }
export PATH
PSQL="$(command -v psql)"
pg_isready -q || { echo "PostgreSQL server is not accepting connections (try: brew services start postgresql@15)." >&2; exit 1; }

echo "== Using $("$PSQL" --version)"

if [ "${1:-}" = "--regen" ]; then
  echo "== Regenerating synthetic data and images"
  python3 scripts/generate_data.py
  python3 scripts/make_images.py
fi

echo "== Recreating database $DB"
dropdb --if-exists --force "$DB"
createdb "$DB"

run() { "$PSQL" -X -q -v ON_ERROR_STOP=1 -d "$DB" "$@"; }

echo "== Creating tables (sql/schema.sql)"
run -f sql/schema.sql 2>&1 | grep -v 'does not exist, skipping' || true

echo "== Loading data with COPY and images with \\lo_import (sql/load_data.sql)"
run -f sql/load_data.sql >/dev/null

mkdir -p output
if command -v python3 >/dev/null 2>&1; then
  echo "== Running tests and queries, writing docs/WRITEUP.md"
  python3 scripts/make_writeup.py --db "$DB" --psql "$PSQL"
else
  echo "== python3 not found: running tests and queries without the write-up"
  run -f sql/tests.sql
  "$PSQL" -X -v ON_ERROR_STOP=1 -d "$DB" -f sql/queries.sql > output/queries_output.txt
fi

echo "== Row counts"
run -f sql/counts.sql
echo "Done. Query output: output/queries_output.txt  Picture: output/most_expensive_house.png"
