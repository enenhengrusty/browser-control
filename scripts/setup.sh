#!/usr/bin/env bash
set -euo pipefail

BROWSER="prompt"
CHROME_MODE="auto-connect"
CHROME_PORT="9222"
EDGE_PORT="0"
PROFILE_ROOT="${HOME}/.browser-control"
MCP_CONFIG=""
NO_LAUNCHER="false"
LAUNCH="false"
DRY_RUN="false"

usage() {
  cat <<EOF
Usage: $(basename "$0") [options]

One-command setup wizard for Browser Control on macOS and Linux.

Options:
  --browser <chrome|edge|both>         Browser(s) to configure (default: interactive prompt)
  --chrome-mode <auto-connect|dedicated>
                                       Chrome connection mode (default: auto-connect)
  --chrome-port <port>                 CDP port for Chrome dedicated mode (default: 9222)
  --edge-port <port>                   CDP port for Edge (default: 9222, or 9223 if Chrome uses 9222)
  --profile-root <dir>                 Root directory for persistent profiles (default: ~/.browser-control)
  --mcp-config <path>                  Optional MCP JSON config file to merge into (creates .bak)
  --no-launcher                        Skip creating desktop/launcher scripts
  --launch                             Launch and verify CDP endpoint(s) after setup
  --dry-run                            Print planned actions without writing files
  -h, --help                           Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --browser)
      BROWSER="${2:-}"
      shift 2
      ;;
    --chrome-mode)
      CHROME_MODE="${2:-}"
      shift 2
      ;;
    --chrome-port)
      CHROME_PORT="${2:-}"
      shift 2
      ;;
    --edge-port)
      EDGE_PORT="${2:-}"
      shift 2
      ;;
    --profile-root)
      PROFILE_ROOT="${2:-}"
      shift 2
      ;;
    --mcp-config)
      MCP_CONFIG="${2:-}"
      shift 2
      ;;
    --no-launcher)
      NO_LAUNCHER="true"
      shift
      ;;
    --launch)
      LAUNCH="true"
      shift
      ;;
    --dry-run)
      DRY_RUN="true"
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

case "$CHROME_MODE" in
  auto-connect|dedicated) ;;
  *)
    echo "Invalid --chrome-mode '$CHROME_MODE'. Expected 'auto-connect' or 'dedicated'." >&2
    exit 1
    ;;
esac

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "=== Browser Control Setup ==="

if command -v node >/dev/null 2>&1 && command -v npx >/dev/null 2>&1; then
  echo "[OK] Node.js detected: $(node -v) ($(command -v npx))"
else
  echo "[WARN] Node.js / npx not found on PATH. Install Node.js LTS from https://nodejs.org/ before starting the MCP server." >&2
fi

resolve_chrome() {
  local mac_chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
  if [[ -x "$mac_chrome" ]]; then echo "$mac_chrome"; return 0; fi
  for cmd in google-chrome google-chrome-stable chromium chromium-browser; do
    if command -v "$cmd" >/dev/null 2>&1; then command -v "$cmd"; return 0; fi
  done
  return 1
}

resolve_edge() {
  local mac_edge="/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge"
  if [[ -x "$mac_edge" ]]; then echo "$mac_edge"; return 0; fi
  for cmd in microsoft-edge-stable microsoft-edge msedge; do
    if command -v "$cmd" >/dev/null 2>&1; then command -v "$cmd"; return 0; fi
  done
  return 1
}

CHROME_BIN="$(resolve_chrome || true)"
EDGE_BIN="$(resolve_edge || true)"
echo "Detected Google Chrome : ${CHROME_BIN:-Not found}"
echo "Detected Microsoft Edge: ${EDGE_BIN:-Not found}"

if [[ "$BROWSER" == "prompt" ]]; then
  echo ""
  echo "Which browser(s) do you want to configure?"
  echo "  [1] Google Chrome (uses your real logged-in Chrome via --auto-connect)"
  echo "  [2] Microsoft Edge (persistent Agent-Ready profile via --browserUrl)"
  echo "  [3] Both Chrome and Edge"
  read -r -p "Enter choice (1/2/3, default 1): " choice
  case "${choice:-1}" in
    2) BROWSER="edge" ;;
    3) BROWSER="both" ;;
    *) BROWSER="chrome" ;;
  esac
fi

case "$BROWSER" in
  chrome|edge|both) ;;
  *)
    echo "Invalid --browser '$BROWSER'. Expected chrome, edge, or both." >&2
    exit 1
    ;;
esac

USE_CHROME="false"
USE_EDGE="false"
[[ "$BROWSER" == "chrome" || "$BROWSER" == "both" ]] && USE_CHROME="true"
[[ "$BROWSER" == "edge" || "$BROWSER" == "both" ]] && USE_EDGE="true"

if [[ "$EDGE_PORT" == "0" ]]; then
  if [[ "$USE_CHROME" == "true" && "$USE_EDGE" == "true" && "$CHROME_MODE" == "dedicated" && "$CHROME_PORT" == "9222" ]]; then
    EDGE_PORT="9223"
  else
    EDGE_PORT="9222"
  fi
fi

create_launcher() {
  local kind="$1"
  local port="$2"
  local profile_dir="$3"
  local launcher_path="${PROFILE_ROOT}/launch-${kind}.sh"

  if [[ "$DRY_RUN" == "true" ]]; then
    echo "[DryRun] Would create launcher: ${launcher_path} (port ${port})"
    return
  fi

  mkdir -p "$PROFILE_ROOT"
  cat > "$launcher_path" <<EOF
#!/usr/bin/env bash
exec "${SCRIPT_DIR}/ensure_browser_cdp.sh" --browser "${kind}" --port "${port}" --user-data-dir "${profile_dir}"
EOF
  chmod +x "$launcher_path"
  echo "[OK] Launcher script created: ${launcher_path}"

  if [[ "$(uname -s)" == "Darwin" && -d "${HOME}/Desktop" ]]; then
    local label="Chrome (Agent Ready).command"
    [[ "$kind" == "edge" ]] && label="Edge (Agent Ready).command"
    cp "$launcher_path" "${HOME}/Desktop/${label}"
    chmod +x "${HOME}/Desktop/${label}"
    echo "[OK] macOS Desktop shortcut created: ${HOME}/Desktop/${label}"
  elif [[ "$(uname -s)" == "Linux" ]]; then
    local app_dir="${HOME}/.local/share/applications"
    mkdir -p "$app_dir"
    local title="Chrome (Agent Ready)"
    [[ "$kind" == "edge" ]] && title="Edge (Agent Ready)"
    cat > "${app_dir}/browser-control-${kind}.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=${title}
Exec=${launcher_path}
Terminal=false
Categories=Network;WebBrowser;
EOF
    echo "[OK] Linux desktop entry created: ${app_dir}/browser-control-${kind}.desktop"
  fi
}

if [[ "$USE_CHROME" == "true" ]]; then
  if [[ "$CHROME_MODE" == "auto-connect" ]]; then
    echo "[OK] Chrome mode: --auto-connect (attaches to your everyday logged-in Chrome)"
  else
    CHROME_PROFILE="${PROFILE_ROOT}/chrome-profile"
    if [[ "$DRY_RUN" == "true" ]]; then
      echo "[DryRun] Would create dedicated Chrome profile dir: ${CHROME_PROFILE}"
    else
      mkdir -p "$CHROME_PROFILE"
      echo "[OK] Chrome dedicated persistent profile: ${CHROME_PROFILE}"
    fi
    [[ "$NO_LAUNCHER" == "false" ]] && create_launcher "chrome" "$CHROME_PORT" "$CHROME_PROFILE"
  fi
fi

if [[ "$USE_EDGE" == "true" ]]; then
  EDGE_PROFILE="${PROFILE_ROOT}/edge-profile"
  if [[ "$DRY_RUN" == "true" ]]; then
    echo "[DryRun] Would create Edge profile dir: ${EDGE_PROFILE}"
  else
    mkdir -p "$EDGE_PROFILE"
    echo "[OK] Edge persistent profile: ${EDGE_PROFILE}"
  fi
  [[ "$NO_LAUNCHER" == "false" ]] && create_launcher "edge" "$EDGE_PORT" "$EDGE_PROFILE"
fi

build_snippet_json() {
  local entries=()
  if [[ "$USE_CHROME" == "true" ]]; then
    if [[ "$CHROME_MODE" == "auto-connect" ]]; then
      entries+=("    \"chrome-devtools\": {
      \"command\": \"npx\",
      \"args\": [
        \"-y\",
        \"chrome-devtools-mcp@latest\",
        \"--auto-connect\",
        \"--no-usage-statistics\"
      ]
    }")
    else
      entries+=("    \"chrome-devtools\": {
      \"command\": \"npx\",
      \"args\": [
        \"-y\",
        \"chrome-devtools-mcp@latest\",
        \"--browserUrl\",
        \"http://127.0.0.1:${CHROME_PORT}\",
        \"--no-usage-statistics\"
      ]
    }")
    fi
  fi
  if [[ "$USE_EDGE" == "true" ]]; then
    entries+=("    \"edge-devtools\": {
      \"command\": \"npx\",
      \"args\": [
        \"-y\",
        \"chrome-devtools-mcp@latest\",
        \"--browserUrl\",
        \"http://127.0.0.1:${EDGE_PORT}\",
        \"--no-usage-statistics\"
      ]
    }")
  fi
  local joined
  joined="$(IFS=$',\n'; echo "${entries[*]}")"
  printf "{\n  \"mcpServers\": {\n%s\n  }\n}\n" "$joined"
}

SNIPPET_JSON="$(build_snippet_json)"

if [[ -n "$MCP_CONFIG" ]]; then
  if [[ "$DRY_RUN" == "true" ]]; then
    echo "[DryRun] Would merge MCP server config into: ${MCP_CONFIG}"
  elif command -v python3 >/dev/null 2>&1; then
    python3 - "$MCP_CONFIG" "$USE_CHROME" "$CHROME_MODE" "$CHROME_PORT" "$USE_EDGE" "$EDGE_PORT" <<'PYEOF'
import json
import os
import shutil
import sys

cfg_path, use_chrome, chrome_mode, chrome_port, use_edge, edge_port = sys.argv[1:7]
parent = os.path.dirname(os.path.abspath(cfg_path))
if parent:
    os.makedirs(parent, exist_ok=True)

data = {}
if os.path.exists(cfg_path):
    shutil.copy2(cfg_path, cfg_path + ".bak")
    print(f"[OK] Backed up existing MCP config to: {cfg_path}.bak")
    with open(cfg_path, "r", encoding="utf-8") as f:
        content = f.read().strip()
        if content:
            data = json.loads(content)

if not isinstance(data.get("mcpServers"), dict):
    data["mcpServers"] = {}

if use_chrome == "true":
    if chrome_mode == "auto-connect":
        data["mcpServers"]["chrome-devtools"] = {
            "command": "npx",
            "args": ["-y", "chrome-devtools-mcp@latest", "--auto-connect", "--no-usage-statistics"],
        }
    else:
        data["mcpServers"]["chrome-devtools"] = {
            "command": "npx",
            "args": ["-y", "chrome-devtools-mcp@latest", "--browserUrl", f"http://127.0.0.1:{chrome_port}", "--no-usage-statistics"],
        }
if use_edge == "true":
    data["mcpServers"]["edge-devtools"] = {
        "command": "npx",
        "args": ["-y", "chrome-devtools-mcp@latest", "--browserUrl", f"http://127.0.0.1:{edge_port}", "--no-usage-statistics"],
    }

with open(cfg_path, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2)
    f.write("\n")
print(f"[OK] Updated MCP config: {cfg_path}")
PYEOF
  else
    echo "[WARN] python3 not found; please paste the JSON snippet below into ${MCP_CONFIG} manually." >&2
  fi
fi

echo ""
echo "=== MCP Configuration Snippet ==="
echo "$SNIPPET_JSON"

if [[ "$LAUNCH" == "true" && "$DRY_RUN" == "false" ]]; then
  if [[ "$USE_CHROME" == "true" && "$CHROME_MODE" == "dedicated" && -n "$CHROME_BIN" ]]; then
    "${SCRIPT_DIR}/ensure_browser_cdp.sh" --browser chrome --port "$CHROME_PORT" --user-data-dir "${PROFILE_ROOT}/chrome-profile"
  fi
  if [[ "$USE_EDGE" == "true" && -n "$EDGE_BIN" ]]; then
    "${SCRIPT_DIR}/ensure_browser_cdp.sh" --browser edge --port "$EDGE_PORT" --user-data-dir "${PROFILE_ROOT}/edge-profile"
  fi
fi

echo "=== Next Steps ==="
if [[ "$USE_CHROME" == "true" && "$CHROME_MODE" == "auto-connect" ]]; then
  echo "[Chrome] 1. Open your everyday Google Chrome and go to: chrome://inspect/#remote-debugging"
  echo "[Chrome] 2. Check 'Allow remote debugging' (one-time browser setting)."
  echo "[Chrome] 3. Reload your AI client and click 'Allow' when Chrome asks to confirm the connection."
fi
if [[ "$USE_CHROME" == "true" && "$CHROME_MODE" == "dedicated" ]]; then
  echo "[Chrome] Open your Chrome (Agent Ready) launcher and sign in / enable Google Sync once."
fi
if [[ "$USE_EDGE" == "true" ]]; then
  echo "[Edge]   Open your Edge (Agent Ready) launcher and sign in / enable Microsoft Sync once."
fi
echo "Reload or restart your AI client so it picks up the updated MCP config."
