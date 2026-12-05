# Installation & Agent-Guided Setup Playbook

This document is designed for **both human users and AI Coding Agents** (Antigravity, Claude Code, Cursor, Windsurf, VS Code Copilot, Cline, etc.).

If you are an AI agent asked to install or configure `browser-control`, follow **Section 1** step by step.

---

## 1. Agent-Guided Setup Protocol (For AI Agents)

When a user asks you to install `browser-control` or set up browser automation:

### Step 1: Ask One Clarifying Question
Ask the user **one** question before making changes:
> *"Which browser(s) would you like me to configure: **Google Chrome**, **Microsoft Edge**, or **Both**?"*

- **Google Chrome** defaults to **`--auto-connect`**, attaching directly to the user's **real everyday logged-in Chrome** (zero profile migration; all existing logins, cookies, extensions, and tabs work immediately).
- **Microsoft Edge** defaults to **`--browserUrl http://127.0.0.1:9222`** with a dedicated persistent `EdgeProfile` (required by Chromium/Edge 136+ and avoids Startup Boost traps).

### Step 2: Check Prerequisites
Verify the host OS and confirm `node` and `npx` are available:
- **Windows (PowerShell)**:
  ```powershell
  node -v; npx.cmd -v
  ```
- **macOS / Linux (Bash)**:
  ```bash
  node -v && npx -v
  ```
If `node` or `npx` is missing, instruct the user to install **Node.js LTS** (`https://nodejs.org/`) and pause until it is available.

### Step 3: Install the Skill into the Client's Skills Directory
If not already cloned into the client's skills folder, clone `https://github.com/enenhengrusty/browser-control.git` into the appropriate location (for example, `~/.gemini/config/skills/browser-control` or `~/.claude/skills/browser-control`).

### Step 4: Run the One-Command Setup Script (Non-Interactive)
Run the setup script from the repository root with explicit flags so it never hangs waiting on interactive `stdin`:

- **Windows (PowerShell)**:
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\scripts\setup.ps1 -Browser <chrome|edge|both> -McpConfigPath "<CLIENT_MCP_CONFIG_PATH>" -Launch
  ```
- **macOS / Linux (Bash)**:
  ```bash
  chmod +x ./scripts/setup.sh ./scripts/ensure_browser_cdp.sh
  ./scripts/setup.sh --browser <chrome|edge|both> --mcp-config "<CLIENT_MCP_CONFIG_PATH>" --launch
  ```

This safely backs up `<CLIENT_MCP_CONFIG_PATH>` to `.bak`, merges `chrome-devtools` and/or `edge-devtools` without overwriting existing servers, creates `Edge (Agent Ready)` shortcuts when Edge is selected, and launches/verifies Edge CDP if `-Launch` / `--launch` is passed.

### Step 5: Client MCP Config Paths Reference
Use the table below to locate the user's MCP configuration file (on Windows, always use `"command": "npx.cmd"`):

| AI Client | Typical MCP Config Path |
| :--- | :--- |
| **Antigravity** | `~/.gemini/config/mcp_config.json` (Windows: `%USERPROFILE%\.gemini\config\mcp_config.json`) |
| **Claude Code** | `~/.claude.json` or project `.mcp.json` (or `claude mcp add ...`) |
| **Claude Desktop** | macOS: `~/Library/Application Support/Claude/claude_desktop_config.json`<br>Windows: `%APPDATA%\Claude\claude_desktop_config.json` |
| **Cursor** | `~/.cursor/mcp.json` (or `.cursor/mcp.json` in workspace) |
| **Windsurf** | `~/.codeium/windsurf/mcp_config.json` |
| **VS Code / Copilot** | `.vscode/mcp.json` (uses `"servers"` key instead of `"mcpServers"`) |
| **Cline** | VS Code globalStorage `saoudrizwan.claude-dev/settings/cline_mcp_settings.json` |

> **Important for VS Code `.vscode/mcp.json`**: VS Code uses `"servers"` instead of `"mcpServers"`. Merge the generated server object under `"servers"` if configuring VS Code workspace MCP.

### Step 6: Coach the User (Exact Onboarding Checklist)
Walk the user through the browser-specific steps below:

- **If Google Chrome (`--auto-connect`) was configured**:
  1. Open your everyday **Google Chrome** and navigate to **`chrome://inspect/#remote-debugging`**.
  2. Check **Allow remote debugging** (one-time browser setting).
  3. **Reload or restart your AI client** so it loads `chrome-devtools`.
  4. When Chrome shows the **"Allow remote debugging?"** prompt on connection, click **Allow**. All of your existing real Chrome logins, cookies, bookmarks, and open tabs are ready immediately!

- **If Microsoft Edge (`--browserUrl`) was configured**:
  1. **Reload or restart your AI client** so it loads `edge-devtools`.
  2. In the **`Edge (Agent Ready)`** window (also available via the Desktop shortcut / launcher), sign into your Microsoft account and enable Sync once so bookmarks and logins persist across all future sessions.
  3. Optionally pin the **`Edge (Agent Ready)`** shortcut to your Taskbar or Dock.

### Step 7: Run End-to-End Verification
After the user reloads MCP:
1. Call `list_pages` on `chrome-devtools` (or `edge-devtools`).
2. Call `new_page` (`https://example.com`), confirm it loads, and call `close_page` to clean up.
3. Confirm to the user that the browser connection is live and ready.

---

## 2. Understanding Chrome's "Allow remote debugging?" Prompt & Optional Dedicated Profile Mode

Starting with **Chromium 136+**, both Chrome and Edge block `--remote-debugging-port` on the **default** `User Data` directory to protect session cookies from infostealers.

Starting with **Chrome 144+**, Google introduced `chrome://inspect/#remote-debugging` + `--autoConnect` so tools can attach to your **real everyday logged-in Chrome**:
- **Benefit**: Zero profile migration; you keep your exact daily Chrome cookies, extensions, and open tabs.
- **Trade-off**: By design, Chrome shows an `"Allow remote debugging?"` confirmation banner on fresh MCP connections (and has no "Remember forever" toggle).

If you ever prefer a **zero-prompt dedicated Chrome profile** (`--browserUrl` + separate `--user-data-dir`, where you sign in once via Google Sync), pass `-ChromeMode dedicated` (Windows) or `--chrome-mode dedicated` (macOS/Linux):
```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\setup.ps1 -Browser chrome -ChromeMode dedicated -Launch
```
Or see [`examples/mcp_config.chrome.dedicated.json`](examples/mcp_config.chrome.dedicated.json).

---

## 3. Manual Setup Guide

### Windows (PowerShell)

1. **Google Chrome (real everyday Chrome via `--auto-connect`)**:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\setup.ps1 -Browser chrome
   ```
   Or copy [`examples/mcp_config.chrome.windows.json`](examples/mcp_config.chrome.windows.json).
   Then open `chrome://inspect/#remote-debugging` in Chrome and enable remote debugging.

2. **Microsoft Edge (`--browserUrl http://127.0.0.1:9222`)**:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\setup.ps1 -Browser edge -Launch
   ```
   Or launch Edge manually with [`scripts/ensure_edge_cdp.ps1`](scripts/ensure_edge_cdp.ps1) and use [`examples/mcp_config.edge.windows.json`](examples/mcp_config.edge.windows.json).

3. **Both Chrome (`--auto-connect`) and Edge (`http://127.0.0.1:9222`)**:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\setup.ps1 -Browser both -Launch
   ```
   Use [`examples/mcp_config.both.json`](examples/mcp_config.both.json) (change `"command": "npx"` to `"command": "npx.cmd"` on Windows).

### macOS & Linux (Bash)

1. Make scripts executable:
   ```bash
   chmod +x ./scripts/setup.sh ./scripts/ensure_browser_cdp.sh
   ```
2. Run setup:
   ```bash
   ./scripts/setup.sh --browser chrome
   # or --browser edge --launch
   # or --browser both --launch
   ```
3. Merge the printed JSON snippet (or the matching file in `examples/`) into your AI client's MCP config.

---

## 4. Troubleshooting Matrix

| Symptom | Cause | Fix |
| :--- | :--- | :--- |
| **`spawn npx ENOENT` on Windows** | MCP client cannot resolve `npx` without `.cmd` | Change `"command": "npx"` to `"command": "npx.cmd"` in your MCP config. |
| **`--auto-connect` fails to find Chrome** | `chrome://inspect/#remote-debugging` is not enabled, or Chrome < 144 | Open `chrome://inspect/#remote-debugging` in Chrome 144+ and check **Allow remote debugging**. |
| **Chrome prompts "Allow remote debugging?" again** | MCP server restarted or reconnected | Click **Allow** in Chrome, or keep your AI client session open. |
| **Edge ignores `--remote-debugging-port`** | Pointing at Edge's default `User Data` directory on Chromium 136+ | Use [`scripts/ensure_edge_cdp.ps1`](scripts/ensure_edge_cdp.ps1) or [`scripts/ensure_browser_cdp.sh`](scripts/ensure_browser_cdp.sh) (uses a dedicated `EdgeProfile` automatically). |
| **Port `9222` already in use** | Another browser or service is bound to `9222` | Pass `-EdgePort 9223` / `--edge-port 9223`. |
