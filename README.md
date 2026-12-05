# Browser Control Skill (Google Chrome & Microsoft Edge)

A cross-platform **Browser Automation Skill & Setup Toolkit** for AI Coding Agents, supporting both **Google Chrome** and **Microsoft Edge** via Chrome DevTools Protocol (`chrome-devtools-mcp`).

Attach directly to your **real logged-in Chrome** (`--auto-connect`) or a **persistent Edge profile** (`--browserUrl`)—**preserving your logins, cookies, and bookmarks** without stealing your physical mouse cursor. Includes a one-command setup script and an **Agent-Guided Installation Playbook (`INSTALL.md`)** so any AI agent can configure and walk users through setup automatically.

---

## Install with Your AI Agent (Recommended)

Copy and paste this prompt into **Antigravity**, **Claude Code**, **Cursor**, **Windsurf**, or **Cline**:

> *"Clone `https://github.com/enenhengrusty/browser-control.git` into my agent skills directory, read `INSTALL.md`, and guide me through setting up browser control for Chrome and/or Edge."*

Your AI agent will ask which browser(s) you want, run the setup script, safely merge your MCP config (with `.bak` backup), coach you through enabling `chrome://inspect/#remote-debugging` (for Chrome) or signing into Edge, and verify the connection.

---

## Browser Modes Compared

| Browser / Mode | Connection Flag | Logins & Cookies | Best For |
| :--- | :--- | :--- | :--- |
| **Google Chrome (Default)** | `--auto-connect` | **Uses your real everyday Chrome** (zero migration) | Daily browsing & authenticated workflows in your main Chrome |
| **Microsoft Edge (Default)** | `--browserUrl http://127.0.0.1:9222` | Persistent `EdgeProfile` (avoiding Chromium 136+ & Startup Boost blocks) | Edge users or running Chrome + Edge side by side |
| **Chrome Dedicated Profile (Optional)** | `--browserUrl http://127.0.0.1:9222` | Dedicated `ChromeProfile` (sign in once via Sync) | Users who prefer zero `"Allow remote debugging?"` prompts in a separate Chrome profile |
| **Headless Playwright** | `headless=True` | Clean isolated sandbox | Localhost dev testing, CI/E2E suites, stateless scraping |

---

## Quickstart (CLI)

### Prerequisites
- **Node.js LTS** (`node` & `npx` on `PATH`) — [`https://nodejs.org/`](https://nodejs.org/)
- **Google Chrome** (v144+ recommended for `--auto-connect`) and/or **Microsoft Edge**

### Windows (PowerShell)

```powershell
# Clone into your skills directory (example: Antigravity)
git clone https://github.com/enenhengrusty/browser-control.git "$env:USERPROFILE\.gemini\config\skills\browser-control"
cd "$env:USERPROFILE\.gemini\config\skills\browser-control"

# Interactive setup
powershell -ExecutionPolicy Bypass -File .\scripts\setup.ps1 -Launch

# Or non-interactive with automatic MCP config merge (creates .bak backup first):
powershell -ExecutionPolicy Bypass -File .\scripts\setup.ps1 -Browser chrome -McpConfigPath "$env:USERPROFILE\.gemini\config\mcp_config.json"
```

### macOS & Linux (Bash)

```bash
git clone https://github.com/enenhengrusty/browser-control.git "$HOME/.gemini/config/skills/browser-control"
cd "$HOME/.gemini/config/skills/browser-control"
chmod +x ./scripts/setup.sh ./scripts/ensure_browser_cdp.sh

# Interactive setup
./scripts/setup.sh --launch

# Or non-interactive:
./scripts/setup.sh --browser both --mcp-config "$HOME/.gemini/config/mcp_config.json" --launch
```

See **[INSTALL.md](INSTALL.md)** for full client-specific MCP config paths (Antigravity, Claude Code, Claude Desktop, Cursor, Windsurf, VS Code Copilot, Cline) and troubleshooting.

---

## Core Features

- **Real Browser Session Reuse**: Attaches to your real Chrome (`--auto-connect`) or persistent Edge (`--browserUrl`)—never launches an unwanted blank window for daily tasks.
- **Agent-Guided Onboarding (`INSTALL.md`)**: Step-by-step protocol any AI agent can follow to install, merge MCP configs safely, and coach users.
- **Cross-Platform Setup & Launchers**: `setup.ps1` (Windows) and `setup.sh` (macOS/Linux) plus Edge Startup Boost & Chromium 136+ safe launchers.
- **Low-Token Structured Extraction**: Prefers `evaluate_script` JSON extraction instead of dumping giant accessibility snapshots on large lists/tables.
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
│   ├── ensure_chrome_cdp.ps1             # Windows Chrome CDP launcher (dedicated profile)
│   ├── ensure_edge_cdp.ps1               # Windows Edge CDP launcher (persistent profile)
│   ├── ensure_browser_cdp.sh             # macOS/Linux Chrome & Edge CDP launcher
│   └── edge_driver_example.py            # Playwright connect_over_cdp example
├── examples/
│   ├── mcp_config.chrome.json            # Chrome (macOS/Linux, --auto-connect)
│   ├── mcp_config.chrome.windows.json    # Chrome (Windows npx.cmd, --auto-connect)
│   ├── mcp_config.edge.json              # Edge (macOS/Linux, --browserUrl)
│   ├── mcp_config.edge.windows.json      # Edge (Windows npx.cmd, --browserUrl)
│   ├── mcp_config.both.json              # Chrome (--auto-connect) + Edge (--browserUrl)
│   └── mcp_config.chrome.dedicated.json  # Optional dedicated-profile Chrome (--browserUrl)
└── docs/
    └── EDGE_AUTOMATION_GUIDE.md          # Deep-dive Edge automation & architecture guide
```

---

## Further Reading

- [Agent-Guided Installation Playbook (`INSTALL.md`)](INSTALL.md)
- [Agent Skill Specification (`SKILL.md`)](SKILL.md)
- [Microsoft Edge Cross-Platform Automation Guide (`docs/EDGE_AUTOMATION_GUIDE.md`)](docs/EDGE_AUTOMATION_GUIDE.md)
