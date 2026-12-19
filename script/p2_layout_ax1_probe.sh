#!/usr/bin/env bash
# Runtime AX1 layout probe for P2 screens: overflow, truncation, and clipped controls.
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
  echo "axe is required for the P2 AX1 layout probe" >&2
  exit 1
fi

xcrun simctl install "$UDID" "$APP" >/dev/null

probe_screen() {
  local flag="$1"
  SIMCTL_CHILD_LIKEMINDED_API_BASE_URL="http://127.0.0.1:${PORT}" \
    xcrun simctl launch --terminate-running-process "$UDID" com.gurusharan.likeminded \
    --likeminded-reset-auth-session \
    --likeminded-dev-auth-bypass \
    --likeminded-dev-auth-token "${LIKEMINDED_VALIDATION_USER:-validation-gurusharan}" \
    --likeminded-dev-auth-name "${LIKEMINDED_VALIDATION_NAME:-Gurusharan Gupta}" \
    "$flag" \
    --likeminded-dynamic-type-size accessibility1 >/dev/null
  sleep 7
  local dump
  dump="$(mktemp)"
  axe --output json describe-ui --udid "$UDID" > "$dump"
  python3 - "$dump" "$flag" <<'PY'
import json, sys
raw = json.load(open(sys.argv[1]))
flag = sys.argv[2]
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
for node in nodes:
    text = label(node)
    box = frame(node)
    if "…" in text or text.endswith("..."):
        if "Message " not in text:
            failures.append(f"{flag} truncated label: {text}")
    if box:
        x, y, w, h = box
        # Horizontal suggestion cards sit past the right edge on purpose.
        # Flag only controls that start on-screen and then spill past 390 pt.
        if w > 0 and 0 <= x <= 360 and (x < -1 or x + w > 391):
            if text and text not in ("",):
                failures.append(f"{flag} overflow {text!r}: x={x:.1f} w={w:.1f}")

if flag == "--likeminded-start-chat":
    backs = [n for n in nodes if label(n) in ("Back", "Back Button") or "Back" in label(n)]
    if not backs:
        failures.append("chat missing back button")

if flag == "--likeminded-start-circles":
    labels = [label(n) for n in nodes]
    joined = " | ".join(labels)
    for word in ("Warm", "Expressive", "Supportive"):
        if word not in joined:
            failures.append(f"circles AX1 missing full chip word {word}")
    if "Bi-weekly" in joined and "members" not in joined:
        failures.append("circles AX1 meta line truncated before members")
    if "Bi-weekly · 1" in joined and "members" not in joined:
        failures.append("circles AX1 meta line truncated")
    for node in nodes:
        text = label(node)
        box = frame(node)
        if text in ("Warm", "Expressive", "Supportive") and box:
            _, _, _, h = box
            if h > 56:
                failures.append(f"circles AX1 chip wrapped mid-word: {text} h={h:.1f}")
        if text.endswith("...") or "…" in text:
            failures.append(f"circles AX1 truncated label: {text}")

if failures:
    print("\n".join(failures))
    sys.exit(1)
print(f"P2 AX1 probe passed for {flag}")
PY
}

probe_screen --likeminded-start-circles
probe_screen --likeminded-start-communities
probe_screen --likeminded-start-profile
probe_screen --likeminded-start-settings
probe_screen --likeminded-start-notifications
probe_screen --likeminded-start-chat
probe_screen --likeminded-start-circles
