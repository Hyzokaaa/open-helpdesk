#!/bin/bash
#
# Open Helpdesk - PostgreSQL upgrade for Docker installs
#
# Each PostgreSQL major version keeps its data in its own folder of the volume
# (/var/lib/postgresql/<version>/docker; before 18, the volume itself). When
# docker-compose.yml moves to a new version, the database has to be moved to it:
# until then the postgres service refuses to start, so nothing ever starts on an
# empty database. This script moves it:
#
#   1. finds the newest older database in the volume
#   2. stops the install and dumps that database with the new version's tools
#      (the dump is kept in ./backups)
#   3. loads it into the new version and compares every table's row count
#   4. starts the install again
#
# The old data stays in the volume, untouched, until you remove it yourself.
#
# Usage, from the folder that holds docker-compose.yml:
#   bash upgrade-postgres.sh            # this folder
#   bash upgrade-postgres.sh <folder>   # another install's folder
#
set -euo pipefail
# Git Bash on Windows would turn the container paths below (/var/lib/...) into Windows ones
export MSYS_NO_PATHCONV=1

DIR="${1:-$(cd "$(dirname "$0")" && pwd)}"
cd "$DIR"
SERVICE=postgres
OLD_CONTAINER=ohd-pg-upgrade-old
NEW_CONTAINER=ohd-pg-upgrade-new

compose() { docker compose "$@"; }
fail() { echo "  [ERROR] $*" >&2; exit 1; }

# A value of the postgres service as `docker compose config` resolves it (.env included)
service_value() {
  compose config | awk -v svc="  $SERVICE:" -v key="$1" '
    $0 == svc { inside = 1; next }
    inside && /^  [^ ]/ { exit }
    inside && $1 == key":" { sub(/^[^:]*: */, ""); gsub(/^"|"$/, ""); print; exit }'
}

cleanup() {
  docker rm -f "$OLD_CONTAINER" "$NEW_CONTAINER" >/dev/null 2>&1 || true
}
trap cleanup EXIT

wait_ready() {
  for _ in $(seq 1 60); do
    docker exec "$1" pg_isready -U "$DB_USER" -h 127.0.0.1 >/dev/null 2>&1 && return 0
    sleep 1
  done
  docker logs --tail 20 "$1" >&2
  fail "PostgreSQL in $1 did not start"
}

# Every table of the install's database with its exact row count, to compare both sides
row_counts() {
  docker exec -e PGPASSWORD="$DB_PASSWORD" "$1" psql -h 127.0.0.1 -U "$DB_USER" -d "$DB_NAME" -Atc "
    select table_schema || '.' || table_name || ' ' ||
      (xpath('/row/c/text()', query_to_xml(format('select count(*) as c from %I.%I', table_schema, table_name), false, true, '')))[1]::text
    from information_schema.tables
    where table_type = 'BASE TABLE' and table_schema not in ('pg_catalog', 'information_schema')
    order by 1"
}

command -v docker >/dev/null || fail "docker is not installed"
compose config >/dev/null || fail "no docker-compose.yml in $DIR"

NEW_IMAGE=$(service_value image)
[[ "$NEW_IMAGE" =~ ^postgres:([0-9]+) ]] || fail "the $SERVICE service does not use an official postgres image ($NEW_IMAGE)"
NEW_MAJOR=${BASH_REMATCH[1]}
DB_USER=$(service_value POSTGRES_USER); DB_USER=${DB_USER:-postgres}
DB_PASSWORD=$(service_value POSTGRES_PASSWORD)
DB_NAME=$(service_value POSTGRES_DB); DB_NAME=${DB_NAME:-$DB_USER}
PROJECT=$(compose config | awk '/^name:/ { print $2; exit }')
VOLUME="${PROJECT}_postgres_data"
docker volume inspect "$VOLUME" >/dev/null 2>&1 || { echo "  [OK] No database volume yet ($VOLUME): nothing to move."; exit 0; }

echo ""
echo "  Open Helpdesk - PostgreSQL upgrade"
echo "  Install: $DIR"
echo "  Volume:  $VOLUME"
echo "  Target:  PostgreSQL $NEW_MAJOR ($NEW_IMAGE)"
echo ""

# The databases in the volume: "<version> <data folder>", the pre-18 layout being the volume itself
FOUND=$(docker run --rm --entrypoint sh -v "$VOLUME":/var/lib/postgresql "$NEW_IMAGE" -c '
  for f in /var/lib/postgresql/PG_VERSION /var/lib/postgresql/*/docker/PG_VERSION; do
    [ -s "$f" ] && echo "$(cat "$f") $(dirname "$f")"
  done; true')

if echo "$FOUND" | grep -q "^$NEW_MAJOR "; then
  echo "  [OK] The database is already on PostgreSQL $NEW_MAJOR: nothing to move."
  OLDER=$(echo "$FOUND" | grep -v "^$NEW_MAJOR " || true)
  [ -n "$OLDER" ] && echo "       Data of older versions still in the volume (a backup): $(echo "$OLDER" | tr '\n' ' ')"
  exit 0
fi

OLD=$(echo "$FOUND" | awk -v new="$NEW_MAJOR" '$1 < new' | sort -n | tail -1)
[ -n "$OLD" ] || { echo "  [OK] No older database in the volume: PostgreSQL $NEW_MAJOR starts fresh."; exit 0; }
OLD_MAJOR=${OLD%% *}
OLD_PGDATA=${OLD#* }
OLD_IMAGE="postgres:${OLD_MAJOR}-alpine"
echo "  Found PostgreSQL $OLD_MAJOR data in $OLD_PGDATA"
echo ""
read -r -p "  Stop Open Helpdesk and move the database to PostgreSQL $NEW_MAJOR now? (y/N): " ANSWER
[[ "${ANSWER,,}" == "y" ]] || { echo "  Nothing changed."; exit 0; }

echo "  Stopping the install..."
compose stop >/dev/null

echo "  Starting PostgreSQL $OLD_MAJOR on the old data..."
cleanup
docker run -d --name "$OLD_CONTAINER" -v "$VOLUME":/var/lib/postgresql -e PGDATA="$OLD_PGDATA" "$OLD_IMAGE" >/dev/null
wait_ready "$OLD_CONTAINER"
OLD_COUNTS=$(row_counts "$OLD_CONTAINER")

mkdir -p backups
DUMP="backups/postgres-${OLD_MAJOR}-$(date +%Y%m%d-%H%M%S).sql"
echo "  Dumping it with PostgreSQL $NEW_MAJOR's pg_dumpall into $DUMP..."
docker run --rm --network "container:$OLD_CONTAINER" -e PGPASSWORD="$DB_PASSWORD" "$NEW_IMAGE" \
  pg_dumpall -h 127.0.0.1 -U "$DB_USER" > "$DUMP" || fail "the dump failed; the install is stopped and untouched: start it with 'docker compose up -d' on the previous docker-compose.yml"
docker rm -f "$OLD_CONTAINER" >/dev/null

echo "  Creating the PostgreSQL $NEW_MAJOR database and loading the dump..."
# The image refuses to create its database next to an older one when PGDATA is its default
# folder: the volume is mounted elsewhere, and the data still lands in <volume>/<version>/docker
docker run -d --name "$NEW_CONTAINER" -v "$VOLUME":/srv/postgresql -e PGDATA="/srv/postgresql/$NEW_MAJOR/docker" \
  -e POSTGRES_USER="$DB_USER" -e POSTGRES_PASSWORD="$DB_PASSWORD" -e POSTGRES_DB="$DB_NAME" "$NEW_IMAGE" >/dev/null
wait_ready "$NEW_CONTAINER"
# The new database already has the user and the empty database: those two "already exists" are expected
ERRORS=$(docker exec -i -e PGPASSWORD="$DB_PASSWORD" "$NEW_CONTAINER" psql -h 127.0.0.1 -U "$DB_USER" -d postgres -q -o /dev/null < "$DUMP" 2>&1 \
  | grep -E "ERROR" | grep -vE "role \"$DB_USER\" already exists|database \"$DB_NAME\" already exists" || true)
NEW_COUNTS=$(row_counts "$NEW_CONTAINER")

if [ -n "$ERRORS" ] || [ "$OLD_COUNTS" != "$NEW_COUNTS" ]; then
  [ -n "$ERRORS" ] && echo "$ERRORS" >&2
  [ "$OLD_COUNTS" != "$NEW_COUNTS" ] && diff <(echo "$OLD_COUNTS") <(echo "$NEW_COUNTS") >&2 || true
  docker rm -f "$NEW_CONTAINER" >/dev/null
  docker run --rm --entrypoint sh -v "$VOLUME":/var/lib/postgresql "$NEW_IMAGE" -c "rm -rf /var/lib/postgresql/$NEW_MAJOR"
  fail "the database did not load the same into PostgreSQL $NEW_MAJOR; that copy was removed, the old data and $DUMP are untouched. Nothing starts until this is solved."
fi
docker rm -f "$NEW_CONTAINER" >/dev/null
echo "  [OK] $(echo "$NEW_COUNTS" | wc -l | tr -d ' ') tables moved with the same rows."

echo "  Starting Open Helpdesk..."
compose up -d >/dev/null
echo ""
echo "  [OK] Open Helpdesk runs on PostgreSQL $NEW_MAJOR."
echo "       Kept as a backup: $DUMP, and the PostgreSQL $OLD_MAJOR data in the volume ($OLD_PGDATA)."
echo "       Once you are happy, free that space with:"
if [ "$OLD_PGDATA" = "/var/lib/postgresql" ]; then
  # Before 18 the data was the volume itself: everything but the new version's folder
  echo "       docker run --rm -v $VOLUME:/var/lib/postgresql $NEW_IMAGE sh -c 'find /var/lib/postgresql -mindepth 1 -maxdepth 1 ! -name $NEW_MAJOR -exec rm -rf {} +'"
else
  echo "       docker run --rm -v $VOLUME:/var/lib/postgresql $NEW_IMAGE sh -c 'rm -rf $OLD_PGDATA'"
fi
echo ""
