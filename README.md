# Browser Control Skill (Google Chrome & Microsoft Edge)

A cross-platform **Browser Automation Skill & Setup Toolkit** for AI Coding Agents, supporting both **Google Chrome** and **Microsoft Edge** via Chrome DevTools Protocol (`chrome-devtools-mcp`).

**Zero-Prompt Persistent Profile (v2.0)**: Eliminates the recurring `"Allow remote debugging?"` confirmation dialog, avoids Chromium 136+ default-profile blocks and Edge Startup Boost traps, preserves your logins/cookies/bookmarks across sessions, and never steals your physical mouse cursor.

---

## Install with Your AI Agent (Recommended)

Copy and paste this prompt into **Antigravity**, **Claude Code**, **Cursor**, **Windsurf**, or **Cline**:

> *"Clone `https://github.com/enenhengrusty/browser-control.git` into my agent skills directory, read `INSTALL.md`, and guide me through setting up Zero-Prompt Persistent Profile browser control for Chrome and/or Edge."*

Your AI agent will ask which browser(s) you want, run the one-command setup script, configure your MCP client safely (with backup), and verify the connection.

---

## Connection Modes Compared

| Mode | Permission Prompt | Logins & Cookies | Best For |
| :--- | :--- | :--- | :--- |
| **Mode A: Zero-Prompt Persistent Profile (Recommended)** | **None (0 popups)** | Persistent in dedicated `Agent Ready` profile (sync once) | Daily AI browsing, authenticated workflows, Chrome + Edge side by side |
| **Mode B: Chrome `--autoConnect` (Legacy)** | **Yes (every new MCP session)** | Uses default Chrome profile | Chrome 144+ users who accept clicking "Allow" on each reconnect |
| **Headless Playwright (`headless=True`)** | None | Clean isolated sandbox | Localhost dev testing, CI/E2E suites, stateless scraping |

---

## Quickstart (CLI)

### Prerequisites
- **Node.js LTS** (`node` & `npx` on `PATH`) — [`https://nodejs.org/`](https://nodejs.org/)
- **Google Chrome** and/or **Microsoft Edge**

### Windows (PowerShell)

```powershell
# Clone into your skills directory (example: Antigravity)
git clone https://github.com/enenhengrusty/browser-control.git "$env:USERPROFILE\.gemini\config\skills\browser-control"
cd "$env:USERPROFILE\.gemini\config\skills\browser-control"

# Interactive setup (creates persistent profile, Desktop shortcut, prints MCP JSON, and launches)
powershell -ExecutionPolicy Bypass -File .\scripts\setup.ps1 -Launch

# Or non-interactive with automatic MCP config merge (creates .bak backup first):
powershell -ExecutionPolicy Bypass -File .\scripts\setup.ps1 -Browser both -McpConfigPath "$env:USERPROFILE\.gemini\config\mcp_config.json" -Launch
```

### macOS & Linux (Bash)

```bash
git clone https://github.com/enenhengrusty/browser-control.git "$HOME/.gemini/config/skills/browser-control"
cd "$HOME/.gemini/config/skills/browser-control"
chmod +x ./scripts/setup.sh ./scripts/ensure_browser_cdp.sh

# Interactive setup
./scripts/setup.sh --launch

# Or non-interactive for Chrome/Edge/Both:
./scripts/setup.sh --browser chrome --mcp-config "$HOME/.gemini/config/mcp_config.json" --launch
```

See **[INSTALL.md](INSTALL.md)** for full client-specific MCP config paths (Claude Code, Claude Desktop, Cursor, Windsurf, VS Code Copilot, Cline, Antigravity) and troubleshooting.

---

## Core Features

- **Zero-Prompt Chrome & Edge Support**: Dedicated persistent `--user-data-dir` profiles + `--browserUrl` bypass Chromium 136+ default-profile restrictions and Chrome 144+ `--autoConnect` permission fatigue.
- **Side-by-Side Chrome & Edge**: Run `chrome-devtools` on port `9222` and `edge-devtools` on port `9223` simultaneously without port or profile lock collisions.
- **One-Click Desktop Shortcuts**: `setup.ps1` / `setup.sh` creates `"Chrome (Agent Ready)"` and `"Edge (Agent Ready)"` launchers.
- **Low-Token Structured Extraction**: Recommends `evaluate_script` JSON extraction instead of dumping massive accessibility snapshots on large lists/tables.
- **Tab Lifecycle Hygiene**: Reuse matching tabs and close temporary tabs (`close_page`) when finished.
- **SPA Async & Boundary Handling**: Explicit `wait_for` / DOM polling, PDF download escape hatches, nested `iframe` penetration, and clear Human-in-the-Loop boundaries for CAPTCHAs, MFA, and payments.

---

## Repository Structure

```text
browser-control/
├── SKILL.md                              # Main Agent Skill specification (Chrome & Edge)
├── INSTALL.md                            # Agent-Guided Installation & Setup Playbook
├── README.md                             # Project overview & quickstart
├── LICENSE                               # MIT License
├── scripts/
│   ├── setup.ps1                         # Windows one-command setup wizard & MCP merger
│   ├── setup.sh                          # macOS/Linux one-command setup wizard & MCP merger
│   ├── ensure_chrome_cdp.ps1             # Windows Chrome CDP launcher (persistent profile)
│   ├── ensure_edge_cdp.ps1               # Windows Edge CDP launcher (persistent profile)
│   ├── ensure_browser_cdp.sh             # macOS/Linux Chrome & Edge CDP launcher
│   └── edge_driver_example.py            # Playwright connect_over_cdp example
├── examples/
│   ├── mcp_config.chrome.json            # Chrome (macOS/Linux, --browserUrl)
│   ├── mcp_config.chrome.windows.json    # Chrome (Windows npx.cmd, --browserUrl)
│   ├── mcp_config.edge.json              # Edge (macOS/Linux, --browserUrl)
│   ├── mcp_config.edge.windows.json      # Edge (Windows npx.cmd, --browserUrl)
│   ├── mcp_config.both.json              # Chrome (9222) + Edge (9223) side by side
│   └── mcp_config.chrome.autoconnect.json# Optional legacy Chrome 144+ --autoConnect
└── docs/
    └── EDGE_AUTOMATION_GUIDE.md          # Deep-dive Edge automation & architecture guide
```

---

## Further Reading

- [Agent-Guided Installation Playbook (`INSTALL.md`)](INSTALL.md)
- [Agent Skill Specification (`SKILL.md`)](SKILL.md)
- [Microsoft Edge Cross-Platform Automation Guide (`docs/EDGE_AUTOMATION_GUIDE.md`)](docs/EDGE_AUTOMATION_GUIDE.md)
