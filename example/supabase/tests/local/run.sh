#!/usr/bin/env bash
# Runs the database tests on a throwaway local Postgres, without Docker or
# the pgtap extension: a fresh cluster in a temporary directory, the parts
# of Supabase the migrations lean on (stub.sql), the pgTAP assertions the
# tests use (pgtap.sql), every migration in order, optionally the seeds,
# then each tests/database/*.test.sql and the concurrency checks. The
# cluster is removed afterwards.
#
#   tests/local/run.sh                 # migrations + tests
#   tests/local/run.sh --seed          # + the seeds of config.toml, in order
#   tests/local/run.sh <file.test.sql> # only these test files
#   tests/local/run.sh --keep --seed   # leave the database running after,
#                                      # printing how to connect to it
#
# Needs Postgres 15+ binaries (initdb, pg_ctl, psql) on PATH or in PG_BIN.
# `supabase test db` runs the same test files against `supabase start`.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
SUPABASE="$(cd "$HERE/../.." && pwd)"

if [[ -z "${PG_BIN:-}" ]]; then
  if command -v initdb >/dev/null 2>&1; then
    PG_BIN="$(dirname "$(command -v initdb)")"
  else
    PG_BIN="$(ls -d /opt/homebrew/opt/postgresql@*/bin 2>/dev/null | sort -V | tail -1)"
  fi
fi
[[ -x "$PG_BIN/initdb" ]] || { echo "initdb not found; set PG_BIN" >&2; exit 2; }

SEED=0
KEEP=0
TESTS=()
for arg in "$@"; do
  case "$arg" in
    --seed) SEED=1 ;;
    --keep) KEEP=1 ;;
    *) TESTS+=("$arg") ;;
  esac
done
if [[ ${#TESTS[@]} -eq 0 ]]; then
  TESTS=("$SUPABASE"/tests/database/*.test.sql)
fi

WORK="$(mktemp -d)"
PORT=$((54400 + RANDOM % 500))
cleanup() {
  if [[ $KEEP -eq 1 ]]; then
    echo "kept: PGHOST=$WORK PGPORT=$PORT PGUSER=postgres $PG_BIN/psql" \
      "(stop: $PG_BIN/pg_ctl -D $WORK/data stop)"
    return
  fi
  "$PG_BIN/pg_ctl" -D "$WORK/data" -m immediate stop >/dev/null 2>&1 || true
  rm -rf "$WORK"
}
trap cleanup EXIT

"$PG_BIN/initdb" -D "$WORK/data" -U postgres -A trust >/dev/null
"$PG_BIN/pg_ctl" -D "$WORK/data" -l "$WORK/log" -w start \
  -o "-k $WORK -p $PORT -c listen_addresses='' -c fsync=off -c max_connections=50 -c wal_level=logical" >/dev/null

export PGHOST="$WORK" PGPORT="$PORT" PGUSER=postgres PGDATABASE=postgres
export PSQL="$PG_BIN/psql"
run_sql() { "$PSQL" -X -q -v ON_ERROR_STOP=1 "$@"; }

run_sql -f "$HERE/stub.sql" >/dev/null
run_sql -f "$HERE/pgtap.sql" >/dev/null
for migration in "$SUPABASE"/migrations/*.sql; do
  run_sql -f "$migration" >/dev/null 2>"$WORK/migration.err" || {
    echo "migration failed: $(basename "$migration")" >&2
    cat "$WORK/migration.err" >&2
    exit 1
  }
done
echo "migrations: ok"

if [[ $SEED -eq 1 ]]; then
  grep -o '"\./[^"]*\.sql"' "$SUPABASE/config.toml" | tr -d '"' | while read -r seed; do
    run_sql -f "$SUPABASE/$seed" >/dev/null 2>"$WORK/seed.err" || {
      echo "seed failed: $seed" >&2
      cat "$WORK/seed.err" >&2
      exit 1
    }
  done
  echo "seeds: ok"
fi

failed=0
for test in "${TESTS[@]}"; do
  # The real extension is created by the test itself under `supabase test db`.
  output="$(sed '/create extension if not exists pgtap/d' "$test" |
    PGOPTIONS='-c search_path=public,extensions' "$PSQL" -X -q -At -v ON_ERROR_STOP=1 2>&1)" || true
  if grep -qE '^(not ok|# Looks like)|ERROR' <<<"$output"; then
    failed=1
    echo "FAIL $(basename "$test")"
    grep -E '^(not ok|#)|ERROR' <<<"$output" | sed 's/^/  /'
  else
    echo "ok   $(basename "$test") ($(grep -c '^ok' <<<"$output") assertions)"
  fi
done

for check in "$HERE"/*.check.sh; do
  [[ -e "$check" ]] || continue
  if bash "$check"; then
    echo "ok   $(basename "$check")"
  else
    failed=1
    echo "FAIL $(basename "$check")"
  fi
done

exit $failed
