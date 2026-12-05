#!/usr/bin/env bash
set -euo pipefail

BROWSER="chrome"
PORT="9222"
USER_DATA_DIR=""

usage() {
  cat <<EOF
Usage: $(basename "$0") [--browser chrome|edge] [--port 9222] [--user-data-dir <path>]

Launch or verify Google Chrome or Microsoft Edge with CDP enabled on a dedicated
persistent profile (zero-prompt mode) for macOS and Linux.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --browser)
      BROWSER="${2:-}"
      shift 2
      ;;
    --port)
      PORT="${2:-}"
      shift 2
      ;;
    --user-data-dir)
      USER_DATA_DIR="${2:-}"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

case "$BROWSER" in
  chrome|edge) ;;
  *)
    echo "Invalid --browser value '$BROWSER'. Expected 'chrome' or 'edge'." >&2
    exit 1
    ;;
esac

if [[ -z "$USER_DATA_DIR" ]]; then
  if [[ "$BROWSER" == "chrome" ]]; then
    USER_DATA_DIR="$HOME/.browser-control/chrome-profile"
  else
    USER_DATA_DIR="$HOME/.browser-control/edge-profile"
  fi
fi

check_cdp() {
  local resp
  if ! resp="$(curl -fsS --max-time 2 "http://127.0.0.1:${PORT}/json/version" 2>/dev/null)"; then
    return 1
  fi
  if [[ "$resp" == *"webSocketDebuggerUrl"* ]]; then
    return 0
  fi
  return 1
}

resolve_browser_bin() {
  local kind="$1"
  if [[ "$kind" == "chrome" ]]; then
    local mac_chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
    if [[ -x "$mac_chrome" ]]; then
      echo "$mac_chrome"
      return 0
    fi
    for cmd in google-chrome google-chrome-stable chromium chromium-browser; do
      if command -v "$cmd" >/dev/null 2>&1; then
        command -v "$cmd"
        return 0
      fi
    done
  else
    local mac_edge="/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge"
    if [[ -x "$mac_edge" ]]; then
      echo "$mac_edge"
      return 0
    fi
    for cmd in microsoft-edge-stable microsoft-edge msedge; do
      if command -v "$cmd" >/dev/null 2>&1; then
        command -v "$cmd"
        return 0
      fi
    done
  fi
  return 1
}

echo "[Browser CDP Loader] Checking CDP endpoint on http://127.0.0.1:${PORT} (${BROWSER})..."
if check_cdp; then
  echo "[Browser CDP Loader] CDP endpoint http://127.0.0.1:${PORT} is already ready."
  exit 0
fi

if ! BIN="$(resolve_browser_bin "$BROWSER")"; then
  echo "[Browser CDP Loader] Could not find ${BROWSER} executable on this system." >&2
  exit 1
fi

mkdir -p "$USER_DATA_DIR"

echo "[Browser CDP Loader] Starting ${BROWSER}: ${BIN} --remote-debugging-port=${PORT} --user-data-dir=${USER_DATA_DIR}"
nohup "$BIN" \
  "--remote-debugging-port=${PORT}" \
  "--remote-allow-origins=*" \
  "--no-first-run" \
  "--no-default-browser-check" \
  "--user-data-dir=${USER_DATA_DIR}" \
  >/dev/null 2>&1 &

for _ in $(seq 1 20); do
  sleep 0.5
  if check_cdp; then
    echo "[Browser CDP Loader] ${BROWSER} CDP is ready at http://127.0.0.1:${PORT}!"
    exit 0
  fi
done

echo "[Browser CDP Loader] Timeout waiting for ${BROWSER} CDP on port ${PORT}." >&2
exit 1
