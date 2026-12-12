#!/usr/bin/env bash
# Runs supabase/tests/*.test.sql on a throwaway Postgres 17 with pgTAP and a minimal auth stub, so the
# tests need Docker only (`supabase test db` runs the same files on the full local stack).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
name="cfm-pgtap-$$"
work="$(mktemp -d)"
cleanup() { docker rm -f "$name" >/dev/null 2>&1 || true; rm -rf "$work"; }
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

docker run -d --name "$name" -e POSTGRES_PASSWORD=test postgres:17 >/dev/null
until docker exec "$name" pg_isready -U postgres >/dev/null 2>&1; do sleep 1; done
sleep 2 # the image restarts the server once after init
until docker exec "$name" pg_isready -U postgres >/dev/null 2>&1; do sleep 1; done

docker exec "$name" bash -c 'apt-get update -qq && apt-get install -y -qq postgresql-17-pgtap >/dev/null' &
wait $!

psql_in() { docker exec -i "$name" psql -U postgres -v ON_ERROR_STOP=1 -q "$@"; }
psql_in -c 'create extension pgtap' 
psql_in < "$here/auth-stub.sql"
for f in "$here"/../migrations/*.sql; do psql_in < "$f"; done

status=0
for t in "$here"/../tests/*.test.sql; do
  psql_in -tA < "$t" > "$work/out.txt" 2>&1 || status=1
  cat "$work/out.txt"
  if grep -q '^not ok' "$work/out.txt"; then status=1; fi
done
exit $status
