#!/usr/bin/env bash
# Runtime AX1 layout probe: tab labels stay on-screen and Soulmate actions do not truncate.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
UDID="${SIMULATOR_ID:-01D62707-2340-43ED-9116-E65FEE40F0B9}"
APP="$ROOT/.build/ios-simulator/Build/Products/Debug-iphonesimulator/Likeminded.app"
PORT="${PORT:-8798}"

if [[ ! -d "$APP" ]]; then
  echo "missing iOS simulator app at $APP" >&2
  exit 1
fi
if ! command -v axe >/dev/null 2>&1; then
  echo "axe is required for the AX1 layout probe" >&2
  exit 1
fi

xcrun simctl install "$UDID" "$APP" >/dev/null
SIMCTL_CHILD_LIKEMINDED_API_BASE_URL="http://127.0.0.1:${PORT}" \
  xcrun simctl launch --terminate-running-process "$UDID" com.gurusharan.likeminded \
  --likeminded-reset-auth-session \
  --likeminded-dev-auth-bypass \
  --likeminded-dev-auth-token "${LIKEMINDED_VALIDATION_USER:-validation-gurusharan}" \
  --likeminded-dev-auth-name "${LIKEMINDED_VALIDATION_NAME:-Gurusharan Gupta}" \
  --likeminded-start-soulmate \
  --likeminded-dynamic-type-size accessibility1 >/dev/null
sleep 8

DUMP="$(mktemp)"
axe --output json describe-ui --udid "$UDID" > "$DUMP"

python3 - "$DUMP" <<'PY'
import json, sys
raw = json.load(open(sys.argv[1]))
root = raw.get("data", raw)
if isinstance(root, dict) and "result" in root:
    root = root["result"]

def walk(node, out):
    if isinstance(node, dict):
        out.append(node)
        for child in node.get("children") or node.get("Children") or []:
            walk(child, out)
    elif isinstance(node, list):
        for child in node:
            walk(child, out)

nodes = []
walk(root, nodes)

def frame(node):
    f = node.get("frame") or node.get("Frame") or {}
    if isinstance(f, dict):
        return (
            float(f.get("x", f.get("X", 0))),
            float(f.get("y", f.get("Y", 0))),
            float(f.get("width", f.get("Width", 0))),
            float(f.get("height", f.get("Height", 0))),
        )
    return None

def label(node):
    return str(node.get("AXLabel") or node.get("label") or node.get("title") or "")

failures = []
for name in ("Meet", "Circles", "Communities", "Soulmate", "Profile"):
    matches = [n for n in nodes if label(n) == name]
    if not matches:
        failures.append(f"missing tab label {name}")
        continue
    for node in matches:
        box = frame(node)
        if not box:
            continue
        x, y, w, h = box
        if x < -0.5 or x + w > 390.5:
            failures.append(f"{name} tab is off-screen: x={x:.1f} w={w:.1f}")

for node in nodes:
    text = label(node)
    if "…" in text or text.endswith("..."):
        failures.append(f"truncated label: {text}")
    if "Choose after your rece" in text:
        failures.append(f"truncated pending action: {text}")

if failures:
    print("\n".join(failures))
    sys.exit(1)
print("AX1 layout probe passed")
PY
