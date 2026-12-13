#!/bin/bash
set -euo pipefail

# Open Helpdesk - Automatic updates on the experimental channel
# Follows GitLab dev without anyone running update.sh: every few minutes it looks for new commits
# and, once they have settled, builds them aside, deploys them and checks the backend answers.
# If the build fails nothing changes; if the backend does not come back, the previous commit
# returns and the failed one is not tried again (the next one is).
#
# Usage (as root, on an install already on the experimental channel: bash update.sh --experimental):
#   bash autoupdate.sh                       # one check now, deploying if dev moved and settled
#   bash autoupdate.sh --install             # check every 5 minutes (systemd timer)
#   bash autoupdate.sh --install --insecure  # same, without checking GitLab's TLS certificate
#   bash autoupdate.sh --uninstall           # stop checking
#   bash autoupdate.sh --pause | --resume    # hold deployments (a demo, say) and let them go on
#   bash autoupdate.sh --status              # what is deployed, paused, failed and done lately
#
# The same variables as update.sh say where the install lives; --install keeps them for the timer.
#
# The installation's admins hear of each deployment by their usual ways (email, the app, Matrix, as
# each one chose in their notification settings): when it starts, when it is all in, and when it
# fails and why. The script tells the running backend (see announce_update), so it needs nothing set.

INSTALL_DIR="${INSTALL_DIR:-/opt/open-helpdesk}"
WEB_ROOT="${WEB_ROOT:-/var/www/openhelpdesk}"
SERVICE_NAME="${SERVICE_NAME:-openhelpdesk-backend}"
BACKUP_DIR="${BACKUP_DIR:-$INSTALL_DIR/backups}"
GITLAB_CORE="${GITLAB_CORE:-https://gitlab.openhelpdesk.network/open-helpdesk-core}"
# Minutes between checks, and how long dev must stay still before a deployment (a push often
# comes in several commits: they go out together)
INTERVAL_MINUTES="${INTERVAL_MINUTES:-5}"
SETTLE_MINUTES="${SETTLE_MINUTES:-10}"
# Seconds the backend has to answer /health after a restart (migrations run at start)
HEALTH_TIMEOUT="${HEALTH_TIMEOUT:-180}"
# Database copies taken before deployments with migrations that are kept
KEEP_BACKUPS="${KEEP_BACKUPS:-5}"

BACKEND_DIR="$INSTALL_DIR/backend"
CLIENT_DIR="$INSTALL_DIR/client"
CHANNEL_FILE="$INSTALL_DIR/.update-channel"
STATE_DIR="$INSTALL_DIR/.autoupdate"
STAGING_DIR="$STATE_DIR/staging"
HISTORY="$STATE_DIR/history.log"
REMOTE="gitlab"
BRANCH="dev"
LOCAL_BRANCH="experimental"
UNIT="$SERVICE_NAME-autoupdate"

export PATH="$PATH:/usr/sbin:/usr/local/bin"

# ── Helpers ──

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*"; }
die() { log "[ERROR] $*"; exit 1; }
# One line per deployment or failure, kept apart from the journal so --status can show it
record() { mkdir -p "$STATE_DIR"; echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >> "$HISTORY"; }

has_repo() { [ -d "$1/.git" ]; }

git_in() {
  local dir=$1; shift
  local tls=()
  [ -f "$STATE_DIR/insecure" ] && tls=(-c http.sslVerify=false)
  git "${tls[@]}" -c safe.directory="$dir" -C "$dir" "$@"
}

read_pkg_field() {
  node -p "const p = JSON.parse(require('fs').readFileSync(0, 'utf-8')); (${2}) || ''" < "$1" 2>/dev/null || echo ""
}

# Whether a version is inside a range like ">=1.38.0" or ">=1.38.0 <2.0.0"
version_satisfies() {
  node -e "
    const [, , minVer] = '$2'.match(/^(>=?)(\d+\.\d+\.\d+)/) || [];
    const [, , maxVer] = '$2'.match(/<(\d+\.\d+\.\d+)/) || [];
    const v = '$1'.split('.').map(Number);
    const min = (minVer || '0.0.0').split('.').map(Number);
    const max = (maxVer || '999.999.999').split('.').map(Number);
    const gte = (a, b) => a[0] > b[0] || (a[0] === b[0] && (a[1] > b[1] || (a[1] === b[1] && a[2] >= b[2])));
    const lt = (a, b) => a[0] < b[0] || (a[0] === b[0] && (a[1] < b[1] || (a[1] === b[1] && a[2] < b[2])));
    process.exit(gte(v, min) && lt(v, max) ? 0 : 1);
  " 2>/dev/null
}

# A value from the backend's .env
backend_env() {
  { grep -E "^$1=" "$BACKEND_DIR/.env" 2>/dev/null || true; } | head -1 | cut -d= -f2- | sed -e 's/^["'\'']//' -e 's/["'\'']$//'
}

db_tool() {
  local tool=$1; shift
  local host port user name
  host=$(backend_env DB_HOST); port=$(backend_env DB_PORT); user=$(backend_env DB_USER); name=$(backend_env DB_NAME)
  PGPASSWORD="$(backend_env DB_PASSWORD)" "$tool" -h "${host:-localhost}" -p "${port:-5432}" \
    -U "${user:-postgres}" -d "${name:-open_helpdesk}" "$@"
}

applied_migrations() {
  db_tool psql -tAc 'SELECT "timestamp" FROM migrations' 2>/dev/null | sort -u
}

migrations_in_ref() {
  { git_in "$BACKEND_DIR" ls-tree --name-only "$1" src/database/migrations/ 2>/dev/null || true; } \
    | sed -n 's#.*/\([0-9]\{13\}\)-.*#\1#p' | sort -u
}

# ── Building and deploying ──

# Builds a commit in a copy of its own, as a fresh install would: proves it builds before the
# running install is touched. The log stays next to the state for --status and for whoever looks.
stage_build() {
  local name=$1 dir=$2 sha=$3 out="$STAGING_DIR/$1"
  rm -rf "$out" && mkdir -p "$out" || return 1
  git_in "$dir" archive "$sha" | tar -x -C "$out" || return 1
  if (cd "$out" && npm ci --no-audit --no-fund && npm run build) > "$STATE_DIR/$name-build.log" 2>&1; then
    rm -rf "$out"
    return 0
  fi
  rm -rf "$out"
  return 1
}

# The same steps update.sh takes, so an install looks the same whichever of the two updated it
deploy_backend() {
  local sha=$1
  git_in "$BACKEND_DIR" checkout -- package-lock.json 2>/dev/null || true
  git_in "$BACKEND_DIR" checkout -B "$LOCAL_BRANCH" "$sha" --quiet || return 1
  (cd "$BACKEND_DIR" && npm install --production=false --no-audit --no-fund && npm run build) > "$STATE_DIR/backend-deploy.log" 2>&1 || return 1
  # Whatever restarts the service must not keep the check's lock open
  systemctl restart "$SERVICE_NAME" 9>&-
}

deploy_client() {
  local sha=$1
  git_in "$CLIENT_DIR" checkout -- package-lock.json 2>/dev/null || true
  git_in "$CLIENT_DIR" checkout -B "$LOCAL_BRANCH" "$sha" --quiet || return 1
  (cd "$CLIENT_DIR" && npm install --no-audit --no-fund && npm run build) > "$STATE_DIR/client-deploy.log" 2>&1 || return 1
  # Old files go only once the new ones are in, so the site is never empty
  if command -v rsync &>/dev/null; then
    rsync -a --delete-after "$CLIENT_DIR/dist/" "$WEB_ROOT/"
  else
    rm -rf "${WEB_ROOT:?}"/* && cp -r "$CLIENT_DIR/dist/"* "$WEB_ROOT/"
  fi
}

# Tells the installation's admins about this deployment, through the backend running now: an event
# (started, finished or failed), the version it goes from and to, and for a failure why (build,
# backup, start, client). The token is derived from the backend's JWT_SECRET, as the backend checks
# it; it travels in a header read from stdin, so it never shows in the process list. A backend that
# does not answer, or is too old to know these notices, only leaves a line in the log.
announce_update() {
  local event=$1 from=$2 to=$3 failure=${4:-} port request
  port=$(backend_env PORT)
  request=$(OH_SECRET="$(backend_env JWT_SECRET)" OH_EVENT="$event" OH_FROM="$from" OH_TO="$to" OH_FAILURE="$failure" node -e '
    const e = process.env;
    if (!e.OH_SECRET) process.exit(1);
    const token = require("crypto").createHmac("sha256", e.OH_SECRET).update("open-helpdesk update notices").digest("hex");
    const body = { event: e.OH_EVENT, from: e.OH_FROM, to: e.OH_TO, ...(e.OH_FAILURE ? { failure: e.OH_FAILURE } : {}) };
    process.stdout.write("Authorization: Bearer " + token + "\n" + JSON.stringify(body));
  ' 2>/dev/null) || { log "[!] The admins could not be told the update $event (no JWT_SECRET in the backend's .env?)."; return 0; }
  if ! head -1 <<< "$request" | curl -fsS --max-time 20 -o /dev/null -X POST -H @- -H 'Content-Type: application/json' \
      --data "$(tail -n +2 <<< "$request")" "http://127.0.0.1:${port:-3000}/system/update-events" 2>/dev/null; then
    log "[!] The admins could not be told the update $event (the backend did not take it)."
  fi
}

# The backend answers once it has run its migrations and listens
wait_healthy() {
  local port waited=0
  port=$(backend_env PORT)
  while [ "$waited" -lt "$HEALTH_TIMEOUT" ]; do
    curl -sf --max-time 5 "http://127.0.0.1:${port:-3000}/health" > /dev/null 2>&1 && return 0
    sleep 5
    waited=$((waited + 5))
  done
  return 1
}

# A copy of the database before migrations it has not run; the oldest ones go past KEEP_BACKUPS
backup_before_migrations() {
  local sha=$1 file
  command -v pg_dump &>/dev/null || return 1
  mkdir -p "$BACKUP_DIR"
  file="$BACKUP_DIR/before-autoupdate-$(date +%Y%m%d-%H%M%S)-${sha:0:8}.dump"
  db_tool pg_dump -Fc > "$file" 2>/dev/null && [ -s "$file" ] || { rm -f "$file"; return 1; }
  ls -1t "$BACKUP_DIR"/before-autoupdate-*.dump 2>/dev/null | tail -n +$((KEEP_BACKUPS + 1)) | xargs -r rm -f
  echo "$file"
}

failed_sha() { cat "$STATE_DIR/failed-$1" 2>/dev/null || true; }
mark_failed() { echo "$2" > "$STATE_DIR/failed-$1"; }

# ── One check ──

# The tip of GitLab dev for a repo, fetched into gitlab/dev; empty if it could not be fetched
remote_tip() {
  local dir=$1
  git_in "$dir" remote get-url "$REMOTE" &>/dev/null || return 0
  # GitLab's release tags too, over any GitHub tag of the same name (GitHub gets its own commit per
  # release): the development version counts from them
  git_in "$dir" fetch "$REMOTE" "+refs/heads/$BRANCH:refs/remotes/$REMOTE/$BRANCH" "+refs/tags/v*:refs/tags/v*" --quiet 2>/dev/null || return 0
  git_in "$dir" rev-parse --verify --quiet "$REMOTE/$BRANCH" 2>/dev/null || true
}

check() {
  mkdir -p "$STATE_DIR"
  # One check at a time: a deployment can outlast the interval
  exec 9> "$STATE_DIR/lock"
  flock -n 9 || { log "A check is already running."; return 0; }

  [ -f "$STATE_DIR/paused" ] && return 0
  if [ "$(cat "$CHANNEL_FILE" 2>/dev/null || true)" != "experimental" ]; then
    log "The install is not on the experimental channel (update.sh --release left it?): nothing to follow."
    return 0
  fi

  local names=() dirs=() cur=() tip=() name dir i changed=false
  has_repo "$BACKEND_DIR" && { names+=(backend); dirs+=("$BACKEND_DIR"); }
  has_repo "$CLIENT_DIR" && { names+=(client); dirs+=("$CLIENT_DIR"); }
  for i in "${!names[@]}"; do
    cur[$i]=$(git_in "${dirs[$i]}" rev-parse HEAD)
    tip[$i]=$(remote_tip "${dirs[$i]}")
    if [ -z "${tip[$i]}" ]; then
      log "Could not fetch $BRANCH for the ${names[$i]} from GitLab; trying again next time."
      return 0
    fi
    # A commit that failed waits for the next one
    [ "${tip[$i]}" = "$(failed_sha "${names[$i]}")" ] && tip[$i]=${cur[$i]}
    [ "${tip[$i]}" != "${cur[$i]}" ] && changed=true
  done
  if [ "$changed" = "false" ]; then
    rm -f "$STATE_DIR/seen"
    return 0
  fi

  # Settling: the same tips seen for SETTLE_MINUTES, so a push in several commits (or backend
  # and client a minute apart) goes out once
  local tips="${tip[*]}" now seen_tips seen_at
  now=$(date +%s)
  read -r seen_at seen_tips 2>/dev/null < "$STATE_DIR/seen" || true
  if [ "${seen_tips:-}" != "$tips" ]; then
    echo "$now $tips" > "$STATE_DIR/seen"
    log "New commits on $BRANCH; deploying once they stay still for $SETTLE_MINUTES minutes."
    return 0
  fi
  [ $((now - seen_at)) -lt $((SETTLE_MINUTES * 60)) ] && return 0

  # The client says which backends it works with
  local bi="" ci=""
  for i in "${!names[@]}"; do
    [ "${names[$i]}" = backend ] && bi=$i
    [ "${names[$i]}" = client ] && ci=$i
  done
  if [ -n "$bi" ] && [ -n "$ci" ]; then
    local compat bver
    compat=$(git_in "$CLIENT_DIR" show "${tip[$ci]}:package.json" | read_pkg_field /dev/stdin 'p.compatibility && p.compatibility.backend')
    bver=$(git_in "$BACKEND_DIR" show "${tip[$bi]}:package.json" | read_pkg_field /dev/stdin 'p.version')
    if [ -n "$compat" ] && [ -n "$bver" ] && ! version_satisfies "$bver" "$compat"; then
      log "The client on $BRANCH needs backend $compat but the backend there is $bver; waiting for both."
      return 0
    fi
  fi

  deploy "$bi" "$ci"
}

# The version a commit carries, as its build reports it (the components' scripts/build-version):
# the release on a release tag, else development work towards the next minor after the newest
# release tag behind it: 1.43.0-dev.48+5116502 is 48 commits after v1.42.0
version_at() {
  local dir=$1 ref=$2 latest commits major minor
  latest=$({ git_in "$dir" tag --merged "$ref" --list 'v*' 2>/dev/null || true; } | { grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' || true; } | sort -V | tail -1)
  if [ -z "$latest" ]; then
    git_in "$dir" show "$ref:package.json" | read_pkg_field /dev/stdin 'p.version'
    return
  fi
  commits=$(git_in "$dir" rev-list --count "$latest..$ref")
  if [ "$commits" = "0" ]; then echo "${latest#v}"; return; fi
  IFS=. read -r major minor _ <<< "${latest#v}"
  echo "$major.$((minor + 1)).0-dev.$commits+$(git_in "$dir" rev-parse --short=7 "$ref")"
}

# Version, for the log and the history
describe() { echo "v$(version_at "$1" "$2")"; }

# What a deployment brings: its commits' titles, and where to read them in full
log_new_commits() {
  local name=$1 dir=$2 from=$3 to=$4
  # head closes the pipe early on a long list: with pipefail, git's SIGPIPE must not stop the deployment
  { git_in "$dir" log --no-merges --format='    %h %s' "$from..$to" || true; } | head -30
  echo "    $GITLAB_CORE/$name/-/compare/$(git_in "$dir" rev-parse --short "$from")...$(git_in "$dir" rev-parse --short "$to")"
}

deploy() {
  local bi=$1 ci=$2 i pi from to
  # The update as the admins read it: the backend's versions (one number for the whole product), or
  # the client's when only the client changes
  pi=$ci
  [ -n "$bi" ] && [ "${tip[$bi]}" != "${cur[$bi]}" ] && pi=$bi
  from=$(version_at "${dirs[$pi]}" "${cur[$pi]}")
  to=$(version_at "${dirs[$pi]}" "${tip[$pi]}")

  # Every changed repo must build on its own first: if one does not, nothing is touched
  for i in "${!names[@]}"; do
    [ "${tip[$i]}" = "${cur[$i]}" ] && continue
    log "Building the ${names[$i]} at $(describe "${dirs[$i]}" "${tip[$i]}") aside..."
    if ! stage_build "${names[$i]}" "${dirs[$i]}" "${tip[$i]}"; then
      mark_failed "${names[$i]}" "${tip[$i]}"
      log "[FAILED] The ${names[$i]} does not build; nothing changed. See $STATE_DIR/${names[$i]}-build.log"
      record "build-failed ${names[$i]} $(describe "${dirs[$i]}" "${tip[$i]}")"
      announce_update failed "$from" "$to" build
      return 0
    fi
  done

  announce_update started "$from" "$to"

  # Backend first: it runs the migrations, and the client it serves must not be newer than it
  if [ -n "$bi" ] && [ "${tip[$bi]}" != "${cur[$bi]}" ]; then
    local pending backup=""
    pending=$(comm -13 <(applied_migrations) <(migrations_in_ref "${tip[$bi]}"))
    if [ -n "$pending" ]; then
      if ! backup=$(backup_before_migrations "${tip[$bi]}"); then
        mark_failed backend "${tip[$bi]}"
        log "[FAILED] The new backend has migrations and the database could not be copied first; nothing changed."
        record "backup-failed backend $(describe "$BACKEND_DIR" "${tip[$bi]}")"
        announce_update failed "$from" "$to" backup
        return 0
      fi
      log "Database copied to $backup before $(echo "$pending" | wc -l | tr -d ' ') migration(s)."
    fi

    log "Deploying the backend $(describe "$BACKEND_DIR" "${cur[$bi]}") → $(describe "$BACKEND_DIR" "${tip[$bi]}"):"
    log_new_commits backend "$BACKEND_DIR" "${cur[$bi]}" "${tip[$bi]}"
    if deploy_backend "${tip[$bi]}" && wait_healthy; then
      record "deployed backend $(describe "$BACKEND_DIR" "${tip[$bi]}") ($(git_in "$BACKEND_DIR" rev-list --count "${cur[$bi]}..${tip[$bi]}") new commit(s))"
    else
      mark_failed backend "${tip[$bi]}"
      log "[FAILED] The new backend did not come up; going back to $(describe "$BACKEND_DIR" "${cur[$bi]}")."
      record "rolled-back backend $(describe "$BACKEND_DIR" "${tip[$bi]}") -> $(describe "$BACKEND_DIR" "${cur[$bi]}")${backup:+ (database copy before its migrations: $backup)}"
      if deploy_backend "${cur[$bi]}" && wait_healthy; then
        log "The previous backend is back."
        [ -n "$backup" ] && log "Any migration it ran stays in the database; the copy from before them is $backup"
        announce_update failed "$from" "$to" start
      else
        # Nobody is left to tell the admins: only this log and the history say so
        log "[ERROR] The previous backend does not come up either: someone must look. See $STATE_DIR/backend-deploy.log"
        record "DOWN backend after going back to $(describe "$BACKEND_DIR" "${cur[$bi]}")"
      fi
      # The client waits: it may need the backend that failed
      return 0
    fi
  fi

  if [ -n "$ci" ] && [ "${tip[$ci]}" != "${cur[$ci]}" ]; then
    log "Deploying the client $(describe "$CLIENT_DIR" "${cur[$ci]}") → $(describe "$CLIENT_DIR" "${tip[$ci]}"):"
    log_new_commits client "$CLIENT_DIR" "${cur[$ci]}" "${tip[$ci]}"
    if deploy_client "${tip[$ci]}"; then
      record "deployed client $(describe "$CLIENT_DIR" "${tip[$ci]}") ($(git_in "$CLIENT_DIR" rev-list --count "${cur[$ci]}..${tip[$ci]}") new commit(s))"
    else
      # The site only changes after the build, so the previous one is still served
      mark_failed client "${tip[$ci]}"
      git_in "$CLIENT_DIR" checkout -B "$LOCAL_BRANCH" "${cur[$ci]}" --quiet || true
      log "[FAILED] The client could not be deployed; the previous one is still served. See $STATE_DIR/client-deploy.log"
      record "failed client $(describe "$CLIENT_DIR" "${tip[$ci]}")"
      announce_update failed "$from" "$to" client
      return 0
    fi
  fi

  rm -f "$STATE_DIR/seen"
  log "[OK] Deployed."
  announce_update finished "$from" "$to"
}

# ── Commands ──

install_timer() {
  has_repo "$BACKEND_DIR" || has_repo "$CLIENT_DIR" || die "No repos found at $INSTALL_DIR"
  [ "$(cat "$CHANNEL_FILE" 2>/dev/null || true)" = "experimental" ] \
    || die "Put the install on the experimental channel first: bash update.sh --experimental"
  command -v pg_dump &>/dev/null || log "[!] pg_dump is missing: updates with migrations will be refused until it is installed."
  command -v flock &>/dev/null || die "flock is missing (package util-linux)"
  mkdir -p "$STATE_DIR"
  if [ "$INSECURE" = "true" ]; then
    log "[!] TLS verification is off for GitLab: use it only on a network you trust."
    touch "$STATE_DIR/insecure"
  else
    rm -f "$STATE_DIR/insecure"
  fi

  # A copy of its own, so the timer does not depend on where this file was downloaded;
  # run --install again to pick up a newer autoupdate.sh
  install -m 755 "$(readlink -f "$0")" "$STATE_DIR/autoupdate.sh"

  cat > "/etc/systemd/system/$UNIT.service" <<UNITEOF
[Unit]
Description=Open Helpdesk automatic update from GitLab dev
After=network-online.target $SERVICE_NAME.service
Wants=network-online.target

[Service]
Type=oneshot
Environment=HOME=/root
Environment=PATH=$(dirname "$(command -v node)"):/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
Environment=INSTALL_DIR=$INSTALL_DIR
Environment=WEB_ROOT=$WEB_ROOT
Environment=SERVICE_NAME=$SERVICE_NAME
Environment=BACKUP_DIR=$BACKUP_DIR
Environment=GITLAB_CORE=$GITLAB_CORE
Environment=SETTLE_MINUTES=$SETTLE_MINUTES
Environment=HEALTH_TIMEOUT=$HEALTH_TIMEOUT
Environment=KEEP_BACKUPS=$KEEP_BACKUPS
ExecStart=/bin/bash $STATE_DIR/autoupdate.sh
UNITEOF

  cat > "/etc/systemd/system/$UNIT.timer" <<UNITEOF
[Unit]
Description=Check GitLab dev for Open Helpdesk every $INTERVAL_MINUTES minutes

[Timer]
OnBootSec=5min
OnUnitInactiveSec=${INTERVAL_MINUTES}min
RandomizedDelaySec=30

[Install]
WantedBy=timers.target
UNITEOF

  systemctl daemon-reload
  systemctl enable --now "$UNIT.timer" > /dev/null
  log "[OK] Checking GitLab dev every $INTERVAL_MINUTES minutes; new commits go out after $SETTLE_MINUTES quiet minutes."
  log "     Hold them with: bash $STATE_DIR/autoupdate.sh --pause   (and --resume, --status)"
  log "     Follow it with: journalctl -u $UNIT -f"
}

uninstall_timer() {
  systemctl disable --now "$UNIT.timer" 2>/dev/null || true
  rm -f "/etc/systemd/system/$UNIT.timer" "/etc/systemd/system/$UNIT.service"
  systemctl daemon-reload
  rm -f "$STATE_DIR/seen" "$STATE_DIR/paused"
  log "[OK] No more automatic updates. The install stays where it is; update.sh still works as before."
}

pause() {
  mkdir -p "$STATE_DIR"
  date '+%Y-%m-%d %H:%M:%S' > "$STATE_DIR/paused"
  record "paused"
  log "[OK] Paused: nothing is deployed until --resume."
}

resume() {
  rm -f "$STATE_DIR/paused"
  record "resumed"
  log "[OK] Resumed: the next check deploys what is new on $BRANCH."
}

status() {
  local name dir f
  echo ""
  for name in backend client; do
    dir="$INSTALL_DIR/$name"
    has_repo "$dir" || continue
    echo "  ${name^}: $(describe "$dir" HEAD)$(case "$(version_at "$dir" HEAD)" in *-*) echo " (experimental)";; *) echo " (stable)";; esac)"
    f=$(failed_sha "$name")
    [ -n "$f" ] && echo "    Not deployed (failed): $(git_in "$dir" rev-parse --short "$f" 2>/dev/null || echo "$f")"
  done
  echo "  Channel: $(cat "$CHANNEL_FILE" 2>/dev/null || echo release)"
  if systemctl is-enabled "$UNIT.timer" &>/dev/null; then
    echo "  Automatic updates: on, every $INTERVAL_MINUTES minutes"
  else
    echo "  Automatic updates: off (bash autoupdate.sh --install)"
  fi
  [ -f "$STATE_DIR/paused" ] && echo "  Paused since $(cat "$STATE_DIR/paused")"
  if [ -s "$HISTORY" ]; then
    echo ""
    echo "  Latest:"
    tail -n 10 "$HISTORY" | sed 's/^/    /'
  fi
  echo ""
}

# ── Main ──

[ "$(id -u)" -eq 0 ] || die "Run it as root (sudo bash autoupdate.sh ...)"

ACTION=check
INSECURE=false
while [ $# -gt 0 ]; do
  case "$1" in
    --install)   ACTION=install ;;
    --uninstall) ACTION=uninstall ;;
    --pause)     ACTION=pause ;;
    --resume)    ACTION=resume ;;
    --status)    ACTION=status ;;
    --insecure)  INSECURE=true ;;
    *) echo "Usage: bash autoupdate.sh [--install [--insecure] | --uninstall | --pause | --resume | --status]"; exit 1 ;;
  esac
  shift
done

case "$ACTION" in
  check)     check ;;
  install)   install_timer ;;
  uninstall) uninstall_timer ;;
  pause)     pause ;;
  resume)    resume ;;
  status)    status ;;
esac
