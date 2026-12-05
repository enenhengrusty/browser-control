# Installation & Agent-Guided Setup Playbook

This document is designed for **both human users and AI Coding Agents** (Antigravity, Claude Code, Cursor, Windsurf, VS Code Copilot, Cline, etc.).

If you are an AI agent asked to install or configure `browser-control`, follow **Section 1** step by step.

---

## 1. Agent-Guided Setup Protocol (For AI Agents)

When a user asks you to install `browser-control` or set up browser automation:

### Step 1: Ask One Clarifying Question
Ask the user **one** question before making changes:
> *"Which browser(s) would you like me to configure for zero-prompt AI control: **Google Chrome**, **Microsoft Edge**, or **Both**?"*

Default to **Mode A (Zero-Prompt Persistent Profile)**—it eliminates the recurring `"Allow remote debugging?"` dialog. Only mention Mode B (`--autoConnect`) if the user explicitly insists on attaching to Chrome's default profile and accepts clicking `"Allow"` on every new MCP session.

### Step 2: Check Prerequisites
Verify the host OS and confirm `node` and `npx` are available:
- Windows (PowerShell):
  ```powershell
  node -v; npx.cmd -v
  ```
- macOS / Linux:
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
  - This creates persistent profile directory/directories under `%LOCALAPPDATA%\BrowserControl\`, creates `"Chrome (Agent Ready)"` / `"Edge (Agent Ready)"` Desktop shortcuts, safely backs up `<CLIENT_MCP_CONFIG_PATH>` to `.bak` and merges `mcpServers` without overwriting existing servers, and launches & verifies the CDP port(s).
- **macOS / Linux (Bash)**:
  ```bash
  chmod +x ./scripts/setup.sh ./scripts/ensure_browser_cdp.sh
  ./scripts/setup.sh --browser <chrome|edge|both> --mcp-config "<CLIENT_MCP_CONFIG_PATH>" --launch
  ```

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

### Step 6: Coach the User (One-Time Onboarding)
Tell the user clearly what to do once setup completes:
1. **Reload / restart your AI client** (or refresh MCP servers) so it loads `chrome-devtools` / `edge-devtools`.
2. **Sign in once** inside the newly opened **`Chrome (Agent Ready)`** / **`Edge (Agent Ready)`** window (and turn on Google Sync / Microsoft Edge Sync if you want bookmarks, passwords, and extensions carried over automatically).
3. **Optional convenience**: Pin the **`Chrome (Agent Ready)`** / **`Edge (Agent Ready)`** Desktop shortcut to your Taskbar or Dock. From now on, every session connects silently with **zero `"Allow remote debugging?"` prompts**.

### Step 7: Run End-to-End Verification
After the user reloads MCP, verify the connection:
1. Call `list_pages` on `chrome-devtools` (or `edge-devtools`).
2. Call `new_page` (`https://example.com`), verify the title/content loads, and call `close_page` to clean up.
3. Confirm to the user that zero permission popups appeared and automation is ready.

---

## 2. Why Mode A Eliminates the "Allow Remote Debugging?" Prompt

Starting with **Chromium 136+**, both Google Chrome and Microsoft Edge block `--remote-debugging-port` on the browser's **default** `User Data` directory to protect primary session cookies from infostealers.

Starting with **Chrome 144+**, Google introduced `chrome://inspect/#remote-debugging` paired with `chrome-devtools-mcp --autoConnect` to attach to the default profile—but **by design, Chrome displays a native `"Allow remote debugging?"` confirmation banner on every fresh MCP connection**, and there is no flag to disable it.

**Mode A (Zero-Prompt Persistent Profile)** solves both constraints cleanly:
1. It launches Chrome and/or Edge with `--remote-debugging-port=<port>` and a **dedicated, permanent, non-default `--user-data-dir`**:
   - Windows: `%LOCALAPPDATA%\BrowserControl\ChromeProfile` (`9222`) & `%LOCALAPPDATA%\BrowserControl\EdgeProfile` (`9222`, or `9223` when running both).
   - macOS / Linux: `~/.browser-control/chrome-profile` & `~/.browser-control/edge-profile`.
2. It connects `chrome-devtools-mcp` via `--browserUrl http://127.0.0.1:<port>`.
3. Because the profile directory is dedicated and persistent:
   - **Zero `"Allow remote debugging?"` prompts** ever.
   - **Zero Edge Startup Boost conflicts** and **zero locking conflicts** with your other normal browser windows.
   - **No `"Chrome is being controlled by automated test software"` banner**.
   - **All logins, cookies, bookmarks, and extensions persist** across restarts just like a regular browser profile.

---

## 3. Manual Setup Guide

### Windows (PowerShell)

1. **Google Chrome only** (port `9222`):
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\setup.ps1 -Browser chrome -Launch
   ```
   Or launch manually:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\ensure_chrome_cdp.ps1
   ```
   Use [`examples/mcp_config.chrome.windows.json`](examples/mcp_config.chrome.windows.json).

2. **Microsoft Edge only** (port `9222`):
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\setup.ps1 -Browser edge -Launch
   ```
   Or launch manually:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\ensure_edge_cdp.ps1
   ```
   Use [`examples/mcp_config.edge.windows.json`](examples/mcp_config.edge.windows.json).

3. **Both Chrome (`9222`) and Edge (`9223`)**:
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
   ./scripts/setup.sh --browser chrome --launch
   # or --browser edge --launch
   # or --browser both --launch
   ```
3. Merge the printed JSON snippet (or [`examples/mcp_config.chrome.json`](examples/mcp_config.chrome.json) / [`examples/mcp_config.edge.json`](examples/mcp_config.edge.json) / [`examples/mcp_config.both.json`](examples/mcp_config.both.json)) into your AI client's MCP config.

---

## 4. Optional Mode B: `--autoConnect` on Default Chrome Profile

If you strictly want to reuse your existing default Chrome profile without signing into a dedicated Agent-Ready profile:
1. Open `chrome://inspect/#remote-debugging` in Chrome 144+ and enable remote debugging.
2. Use [`examples/mcp_config.chrome.autoconnect.json`](examples/mcp_config.chrome.autoconnect.json).
3. **Trade-off**: Chrome will prompt **"Allow remote debugging?"** each time the MCP server starts or reconnects, and you must click **Allow** manually. (Edge does not support Chrome's `--autoConnect` channel discovery.)

---

## 5. Migrating Logins & Bookmarks Safely

- **Recommended**: Sign into your Google Account (Chrome) or Microsoft Account (Edge) inside the **`Agent Ready`** browser window and enable Sync. Your bookmarks, extensions, and saved passwords sync cleanly using the browser's own encryption.
- **Avoid raw-copying `Login Data`**: Modern Chrome and Edge encrypt cookies and saved passwords with OS DPAPI and App-Bound Encryption tied to the original profile/binary context, so raw file copies often fail to decrypt or corrupt profile state.

---

## 6. Troubleshooting Matrix

| Symptom | Cause | Fix |
| :--- | :--- | :--- |
| **`spawn npx ENOENT` on Windows** | MCP client cannot resolve `npx` without `.cmd` | Change `"command": "npx"` to `"command": "npx.cmd"` in your MCP config. |
| **Port `9222` already in use / timeout** | Another browser or service is bound to `9222` | Pass `-ChromePort 9224` / `--chrome-port 9224` (or check `netstat` / `Get-NetTCPConnection -LocalPort 9222`). |
| **Chrome/Edge ignores `--remote-debugging-port`** | Pointing at the default `User Data` directory on Chromium 136+ | Always use a non-default `--user-data-dir` (handled automatically by `setup.ps1` / `setup.sh` / `ensure_*_cdp.*`). |
| **Edge Startup Boost swallows flags** | Default-profile background `msedge.exe` intercepts launch | Mode A uses a dedicated `EdgeProfile`, which avoids Startup Boost completely. |
| **Running Chrome & Edge together fails** | Both configured on port `9222` | Assign `9222` to Chrome (`chrome-devtools`) and `9223` to Edge (`edge-devtools`), as `setup.ps1 -Browser both` does automatically. |
