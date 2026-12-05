# Microsoft Edge Automation & Agent Control Guide (Cross-Platform)

> **Audience**: AI Coding Agents & Developers  
> **Platforms**: Windows / macOS / Linux  
> **Goal**: Standardized, zero-prompt patterns for driving **Microsoft Edge** via Chrome DevTools Protocol (CDP), `chrome-devtools-mcp`, Playwright, or Manifest V3 extensions—without hardcoding machine-specific user paths.

---

## Table of Contents
1. [Cross-Platform Edge Executable Detection](#1-cross-platform-edge-executable-detection)
2. [Four Golden Rules for Edge Automation (Chromium 136+)](#2-four-golden-rules-for-edge-automation-chromium-136)
3. [Option 1: Standard MCP Bridge (`chrome-devtools-mcp`)](#3-option-1-standard-mcp-bridge-chrome-devtools-mcp)
4. [Option 2: Lightweight Python FastMCP Server](#4-option-2-lightweight-python-fastmcp-server)
5. [Option 3: Direct Playwright `connect_over_cdp`](#5-option-3-direct-playwright-connect_over_cdp)
6. [Option 4: Manifest V3 Extension Bridge](#6-option-4-manifest-v3-extension-bridge)
7. [Standard Operating Procedures (SOP)](#7-standard-operating-procedures-sop)
8. [Troubleshooting Matrix](#8-troubleshooting-matrix)

---

## 1. Cross-Platform Edge Executable Detection

Microsoft Edge shares the Chromium engine and 100% of CDP. Always resolve `msedge` dynamically instead of hardcoding user-specific paths.

### Windows (PowerShell)
```powershell
$edgeCmd = Get-Command msedge.exe -ErrorAction SilentlyContinue
if ($edgeCmd) { return $edgeCmd.Source }

$candidates = @(
    "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe",
    "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
    "$env:LocalAppData\Microsoft\Edge\Application\msedge.exe"
)
foreach ($path in $candidates) {
    if (Test-Path $path) { return $path }
}
```

### macOS (Bash)
```bash
EDGE_PATH="/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge"
if [ ! -f "$EDGE_PATH" ]; then
  EDGE_PATH="$(command -v msedge || command -v microsoft-edge || true)"
fi
```

### Linux (Bash)
```bash
command -v microsoft-edge-stable || command -v microsoft-edge || command -v msedge
```

---

## 2. Four Golden Rules for Edge Automation (Chromium 136+)

### Rule 1: Always Use a Dedicated Persistent `--user-data-dir`
- **Why**: Chromium/Edge 136+ blocks `--remote-debugging-port` on the **default** `User Data` directory as an anti-infostealer hardening measure.
- **Solution**: Launch Edge with a dedicated permanent profile directory (e.g. `%LOCALAPPDATA%\BrowserControl\EdgeProfile` on Windows, `~/.browser-control/edge-profile` on macOS/Linux).
- **Benefit**: Eliminates the default-profile block, preserves logins/cookies across sessions, **never triggers `"Allow remote debugging?"` prompts**, and runs cleanly side-by-side with normal Edge windows.

### Rule 2: Handle Edge Startup Boost Safely
- If you ever attach to the default profile (not recommended), Edge's **Startup Boost** keeps headless `msedge.exe` processes resident in the background. Launching Edge with `--remote-debugging-port=9222` forwards arguments to the existing background process and silently drops the debugging flag.
- Using a dedicated `--user-data-dir` (Rule 1) bypasses Startup Boost completely. The included `scripts/ensure_edge_cdp.ps1` handles this automatically.

### Rule 3: Allow Local WebSocket Origins
- Chromium 111+ enforces strict WebSocket origin checks. Always include:
  ```text
  --remote-allow-origins=*
  ```
  Otherwise external CDP clients may receive `403 Forbidden`.

### Rule 4: Avoid Port Collisions When Running Chrome & Edge Together
- Assign `9222` to Google Chrome (`chrome-devtools`) and `9223` to Microsoft Edge (`edge-devtools`), or run `scripts/setup.ps1 -Browser both` / `scripts/setup.sh --browser both`.

---

## 3. Option 1: Standard MCP Bridge (`chrome-devtools-mcp`)

Configure `edge-devtools` in your AI client's MCP config using `--browserUrl`:

```json
{
  "mcpServers": {
    "edge-devtools": {
      "command": "npx",
      "args": [
        "-y",
        "chrome-devtools-mcp@latest",
        "--browserUrl",
        "http://127.0.0.1:9222",
        "--no-usage-statistics"
      ]
    }
  }
}
```
> On **Windows**, set `"command": "npx.cmd"`.

Key MCP tools exposed:
- `list_pages`, `select_page`, `new_page`, `close_page`
- `navigate_page`, `take_snapshot`, `click`, `fill`, `press_key`
- `evaluate_script`, `wait_for`, `take_screenshot`

---

## 4. Option 2: Lightweight Python FastMCP Server

When you need a minimal, Node-free MCP server in Python (`pip install mcp httpx`):

```python
import json
import httpx
from mcp.server.fastmcp import FastMCP

mcp = FastMCP("edge-controller")
CDP_BASE = "http://127.0.0.1:9222"


@mcp.tool()
async def list_tabs() -> str:
    """List open Edge page targets."""
    async with httpx.AsyncClient() as client:
        res = await client.get(f"{CDP_BASE}/json/list")
        tabs = [t for t in res.json() if t.get("type") == "page"]
        return json.dumps(
            [{"id": t["id"], "title": t["title"], "url": t["url"]} for t in tabs],
            ensure_ascii=False,
        )


@mcp.tool()
async def open_url(url: str) -> str:
    """Open a new Edge tab at the given URL."""
    async with httpx.AsyncClient() as client:
        res = await client.put(f"{CDP_BASE}/json/new?{url}")
        return f"Created tab: {res.json().get('id')}"


@mcp.tool()
async def close_tab(tab_id: str) -> str:
    """Close an Edge tab by target ID."""
    async with httpx.AsyncClient() as client:
        res = await client.get(f"{CDP_BASE}/json/close/{tab_id}")
        return f"Closed: {res.text}"


if __name__ == "__main__":
    mcp.run()
```

---

## 5. Option 3: Direct Playwright `connect_over_cdp`

For batch scripts or custom workflows, attach to the running `Agent Ready` Edge instance via `connect_over_cdp` instead of `launch()`:

```python
import asyncio
from playwright.async_api import async_playwright


class EdgeController:
    def __init__(self, endpoint: str = "http://127.0.0.1:9222"):
        self.endpoint = endpoint
        self.pw = None
        self.browser = None

    async def __aenter__(self):
        self.pw = await async_playwright().start()
        self.browser = await self.pw.chromium.connect_over_cdp(self.endpoint)
        return self

    async def __aexit__(self, exc_type, exc_val, exc_tb):
        if self.browser:
            await self.browser.close()
        if self.pw:
            await self.pw.stop()

    async def get_page(self, url_filter: str | None = None):
        contexts = self.browser.contexts
        if not contexts:
            raise RuntimeError("No active browser context found")
        if url_filter:
            for page in contexts[0].pages:
                if url_filter in page.url:
                    await page.bring_to_front()
                    return page
        return await contexts[0].new_page()


async def main():
    async with EdgeController() as edge:
        page = await edge.get_page()
        await page.goto("https://www.bing.com", wait_until="domcontentloaded")
        print(await page.title())
        await page.close()


if __name__ == "__main__":
    asyncio.run(main())
```

---

## 6. Option 4: Manifest V3 Extension Bridge

In locked-down environments where local CDP ports cannot be opened, a minimal Manifest V3 extension can bridge tabs to a local WebSocket server:

```json
{
  "manifest_version": 3,
  "name": "Edge Agent Bridge",
  "version": "1.0.0",
  "description": "Agent Automation Bridge for Microsoft Edge",
  "permissions": ["activeTab", "scripting", "tabs", "storage"],
  "host_permissions": ["<all_urls>"],
  "background": {
    "service_worker": "background.js"
  }
}
```

---

## 7. Standard Operating Procedures (SOP)

1. **Tab Hygiene**: Reuse matching tabs (`select_page`); close temporary tabs (`close_page`) after extraction.
2. **Low-Token Extraction**: Use `evaluate_script` to return compact JSON arrays instead of full DOM/accessibility snapshots on large tables or search feeds.
3. **SPA Async Waiting**: Never snapshot immediately after clicking; use `wait_for` or DOM state polling.
4. **Human-in-the-Loop Boundaries**: Pause and ask the user to act directly in the visible Edge window whenever encountering CAPTCHAs, anti-bot gates, MFA/OTP prompts, QR logins, or payment steps.

---

## 8. Troubleshooting Matrix

| Symptom | Root Cause | Resolution |
| :--- | :--- | :--- |
| **`Connection Refused` on `9222`** | Edge not started with CDP, or default profile blocked by Chromium 136+ | Run `scripts/ensure_edge_cdp.ps1` (Windows) or `scripts/ensure_browser_cdp.sh --browser edge` (macOS/Linux) with a dedicated `--user-data-dir`. |
| **`403 Forbidden` on WebSocket** | Origin check rejected external client | Pass `--remote-allow-origins=*` at launch. |
| **Click has no effect** | Cookie/modal overlay or nested `iframe` | Dismiss overlay or inspect same-origin `iframe.contentDocument`. |
| **Stale data after click** | SPA async render still in progress | Wait for loading indicators to disappear or target selector to appear via `wait_for`. |
| **Profile lock conflict** | Same `--user-data-dir` already open without CDP | Use the dedicated `EdgeProfile` directory or pass a custom `-UserDataDir`. |
