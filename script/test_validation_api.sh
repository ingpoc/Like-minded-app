#!/usr/bin/env bash
# Exercise port ownership without touching any existing listener or DB.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
PID=""
OWNER_PID=""
cleanup() {
  local code=$?
  local child
  for child in "$PID" "$OWNER_PID"; do
    if [[ -n "$child" ]]; then kill "$child" 2>/dev/null || true; wait "$child" 2>/dev/null || true; fi
  done
  if [[ "$code" == 0 ]]; then rm -rf -- "$TMP"; else echo "Test logs: $TMP" >&2; fi
}
trap cleanup EXIT

mkdir "$TMP/wrong-db"
printf '{"wrong":"untouched"}\n' > "$TMP/wrong-db/mvp-store.json"
node - "$TMP/port" "$TMP/wrong-db/mvp-store.json" <<'JS' &
const http = require("node:http");
const fs = require("node:fs");
const server = http.createServer((req,res) => {
  res.setHeader("Content-Type", "application/json");
  res.end(JSON.stringify({status:"ok", service:"likeminded-api", db:"local-json", dbPath:process.argv[3]}));
});
server.listen(0, "127.0.0.1", () => fs.writeFileSync(process.argv[2], String(server.address().port)));
JS
PID="$!"
for i in {1..30}; do
  [[ -s "$TMP/port" ]] && break
  kill -0 "$PID"
  sleep .1
done
[[ -s "$TMP/port" ]]
export PORT="$(cat "$TMP/port")" LIKEMINDED_VALIDATION_DB_DIR="$TMP/validation-db" LIKEMINDED_EVENTS_FILE="$TMP/test-events.jsonl"
if "$ROOT/script/run_validation_api.sh" --check; then
  echo "FAIL: unrelated health response passed validation" >&2; exit 1
fi
expect_launcher_refusal() {
  node - "$ROOT/script/run_validation_api.sh" <<'JS'
const { spawnSync } = require("node:child_process");
const result = spawnSync(process.argv[2], { timeout: 5000, killSignal: "SIGKILL", stdio: "inherit" });
if (result.error || result.status !== 1) {
  console.error("FAIL: launcher did not promptly refuse to start", result.error ?? result.status);
  process.exit(1);
}
JS
}
expect_launcher_refusal >"$TMP/launcher.log" 2>&1
grep -F "Port $PORT is occupied; no process was stopped" "$TMP/launcher.log"
grep -Fq '"error_type":"validation_port_occupied"' "$TMP/test-events.jsonl"
kill -0 "$PID"
curl -fsS --max-time 2 "http://127.0.0.1:$PORT/health" | grep -Fq '"service":"likeminded-api"'
echo "PASS: validation refuses a healthy foreign listener without stopping it."

# An otherwise healthy LikeMindEd server still must not seed the wrong store.
mkdir "$LIKEMINDED_VALIDATION_DB_DIR"
printf '{"sentinel":"keep"}\n' > "$LIKEMINDED_VALIDATION_DB_DIR/mvp-store.json"
if LIKEMINDED_DB_DIR="$LIKEMINDED_VALIDATION_DB_DIR" LIKEMINDED_API_BASE_URL="http://127.0.0.1:$PORT" \
  node "$ROOT/script/seed_validation_data.js" reset > "$TMP/seed.log" 2>&1; then
  echo "FAIL: reset accepted a different validation database" >&2; exit 1
fi
grep -Fq "Refusing to seed" "$TMP/seed.log"
grep -Fxq '{"sentinel":"keep"}' "$LIKEMINDED_VALIDATION_DB_DIR/mvp-store.json"
grep -Fxq '{"wrong":"untouched"}' "$TMP/wrong-db/mvp-store.json"
rm "$LIKEMINDED_VALIDATION_DB_DIR/mvp-store.json"
rmdir "$LIKEMINDED_VALIDATION_DB_DIR"
echo "PASS: a healthy LikeMindEd instance on the wrong database cannot reset or seed."

# A second listener on a different port must not share the same database.
read -r owner_port other_port < <(python3 - <<'PYPORT'
import socket
with socket.socket() as first, socket.socket() as second:
    first.bind(("127.0.0.1", 0))
    second.bind(("127.0.0.1", 0))
    print(first.getsockname()[1], second.getsockname()[1])
PYPORT
)
export DATABASE_URL="" OPENAI_API_KEY=""
PORT="$owner_port" "$ROOT/script/run_validation_api.sh" > "$TMP/owner.log" 2>&1 &
OWNER_PID="$!"
for i in {1..40}; do
  PORT="$owner_port" "$ROOT/script/run_validation_api.sh" --check && break
  kill -0 "$OWNER_PID"
  sleep .1
done
PORT="$owner_port" "$ROOT/script/run_validation_api.sh" --check
# Node normalizes link/.. lexically; the lock must use that same directory.
mkdir "$TMP/wrong-db/nested"
ln -s "$TMP/wrong-db/nested" "$TMP/link"
LIKEMINDED_VALIDATION_DB_DIR="$TMP/link/../validation-db" PORT="$other_port" expect_launcher_refusal > "$TMP/second.log" 2>&1
grep -Fq "already owned by another API; no process was stopped" "$TMP/second.log"
grep -Fq '"error_type":"validation_store_owned","error_message":"Another validation API already owns this database.' "$TMP/test-events.jsonl"
PORT="$owner_port" "$ROOT/script/run_validation_api.sh" --check
echo "PASS: a second validation API cannot open the same store on a different port."
