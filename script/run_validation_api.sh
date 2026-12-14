#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REQUESTED_PORT="${PORT:-8798}"
# Use Node's lexical resolution before the shell opens the directory's lock.
VALIDATION_DB_DIR="$(node -e 'process.stdout.write(require("node:path").resolve(process.argv[1], process.argv[2]))' \
  "$ROOT_DIR" "${LIKEMINDED_VALIDATION_DB_DIR:-data/validation-db}")"
EVENTS_OVERRIDE="${LIKEMINDED_EVENTS_FILE:-}"
EVENTS_FILE="${EVENTS_OVERRIDE:-$HOME/.local/share/developer-observability/sources/likeminded/api.jsonl}"

validation_api_healthy() {
  local body
  body="$(curl -fsS --max-time 2 "http://127.0.0.1:${1:-$REQUESTED_PORT}/health" 2>/dev/null)" || return 1
  printf '%s' "$body" | python3 -c '
import json, os, sys
d = json.load(sys.stdin)
expected = os.path.realpath(os.path.join(sys.argv[1], "mvp-store.json"))
actual = os.path.realpath(d["dbPath"]) if d.get("dbPath") else None
modes = {"local-json"}
if sys.argv[2] == "legacy-owner":
    modes.add("none")
sys.exit(0 if d.get("service") == "likeminded-api" and d.get("status") == "ok" and d.get("db") in modes and actual == expected else 1)
' "$VALIDATION_DB_DIR" "${2:-ready}" 2>/dev/null
}

report_start_failure() {
  (cd "$ROOT_DIR"; LIKEMINDED_EVENTS_FILE="$EVENTS_FILE" node -e '
    require("./services/api/src/lib/events").createEventLog("likeminded-api").emit(
      "validation_api_start", { route: "/health", step: "validation_api_start", status: "error", error_type: process.argv[1], error_message: process.argv[2] });
  ' "$1" "$2") || true
}

if [[ "${1:-}" == "--check" ]]; then
  validation_api_healthy
  exit $?
fi
if [[ "${LIKEMINDED_FORCE_API_RESTART:-0}" != "1" ]] && validation_api_healthy; then
  echo "Validation API already healthy on http://127.0.0.1:$REQUESTED_PORT; reuse"
  exit 0
fi
# The old default can still have a running server from the same checkout.
if [[ "$REQUESTED_PORT" != 8787 ]] && validation_api_healthy 8787 legacy-owner; then
  report_start_failure validation_store_owned "An older validation API already owns this database. Reuse that API or stop it from its owning session."
  echo "The validation database is already served on legacy port 8787; no process was stopped. Use PORT=8787 or stop that API from its owning session." >&2
  exit 1
fi
if lsof -nP -iTCP:"$REQUESTED_PORT" -sTCP:LISTEN -t >/dev/null 2>&1; then
  report_start_failure validation_port_occupied "The validation port is occupied. Use a free port or stop the listener from its owning session."
  echo "Port $REQUESTED_PORT is occupied; no process was stopped. Use a free PORT or stop the API from its owning session." >&2
  exit 1
fi

cd "$ROOT_DIR"
if [[ -f "$ROOT_DIR/.env.local" ]]; then
  set -a && source "$ROOT_DIR/.env.local" && set +a
fi

export PORT="$REQUESTED_PORT"
export HOST=127.0.0.1
export LIKEMINDED_EVENTS_FILE="${EVENTS_OVERRIDE:-${LIKEMINDED_EVENTS_FILE:-$EVENTS_FILE}}"
export DATABASE_URL=""
export LIKEMINDED_DB_DIR="$VALIDATION_DB_DIR"
export APPLE_AUTH_BYPASS=1
export SESSION_SECRET="${SESSION_SECRET:-validation-session-secret-32chars}"
export LIVEKIT_API_KEY="${LIVEKIT_API_KEY:-devkey}"
export LIVEKIT_API_SECRET="${LIVEKIT_API_SECRET:-devsecretdevsecretdevsecret}"
export LIVEKIT_URL="${LIVEKIT_URL:-ws://127.0.0.1:7880}"

# Keep the lock on the inherited descriptor until the API process exits.
mkdir -p "$VALIDATION_DB_DIR"
exec 9>>"$VALIDATION_DB_DIR/.api-owner.lock"
if command -v flock >/dev/null 2>&1; then
  lock_command=(flock -n 9)
elif command -v lockf >/dev/null 2>&1; then
  lock_command=(lockf -t 0 9)
else
  echo "Cannot safely own the validation database: flock or lockf is required." >&2
  exit 1
fi
if ! "${lock_command[@]}"; then
  EVENTS_FILE="$LIKEMINDED_EVENTS_FILE" report_start_failure validation_store_owned "Another validation API already owns this database. Choose a separate validation database or stop the owning API."
  echo "This validation database is already owned by another API; no process was stopped. Choose a different LIKEMINDED_VALIDATION_DB_DIR or stop the owning API." >&2
  exit 1
fi

echo "Starting validation API on http://127.0.0.1:$PORT"
echo "Validation DB: $LIKEMINDED_DB_DIR"
exec node services/api/src/server.js
