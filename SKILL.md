---
name: browser-control
description: Browser automation and visual web control for Google Chrome and Microsoft Edge via Chrome DevTools Protocol (CDP). Attaches to the user's real everyday Chrome (--auto-connect) or persistent Edge (--browserUrl) to preserve logins, cookies, and bookmarks without stealing the physical mouse cursor, while supporting headless Playwright for local dev/testing. Includes low-token structured extraction, SPA async waiting, tab hygiene, PDF/iframe escape hatches, and Human-in-the-Loop verification boundaries.
---

# Browser Control (Google Chrome & Microsoft Edge)

This skill connects AI agents to **Google Chrome** or **Microsoft Edge** via `chrome-devtools-mcp` (Chrome DevTools Protocol, CDP). It attaches to the user's real browser session—**preserving logins, cookies, and bookmarks**—and **never moves the user's physical mouse cursor**.

---

## 0. First-Time Setup Check

If `chrome-devtools` or `edge-devtools` MCP tools are missing, or the user asks to install/configure browser automation:
1. Read **`INSTALL.md`** in this skill directory and follow **Section 1 (Agent-Guided Setup Protocol)**.
2. Ask the user whether they want **Chrome**, **Edge**, or **Both**, run `scripts/setup.ps1` (Windows) or `scripts/setup.sh` (macOS/Linux), and guide them through enabling `chrome://inspect/#remote-debugging` (for Chrome) or signing into `Edge (Agent Ready)`.

---

## 1. Scenario Selection Matrix

| Scenario | Typical Tasks | Recommended Mode | Core Rule |
| :--- | :--- | :--- | :--- |
| **Daily Web & Authenticated Workflows** | Reading docs, webmail, portals, academic databases, filling forms, interactive UI tasks | **Real Chrome (`--auto-connect`)** or **Persistent Edge (`--browserUrl`)** | Preserves real logins, cookies, and bookmarks. Never spawn a throwaway visible blank window for daily tasks. |
| **Local Dev & Automated Testing** | Testing `localhost:3000`, E2E suites, CI pipelines, stateless public scraping, HTML-to-PDF | **Headless Browser** (`playwright` with `headless=True`) | Fast, isolated, and never pops up distracting windows on the user's desktop. |

---

## 2. Connecting & Auto-Waking Browsers

### Google Chrome (`--auto-connect`)
1. Call `list_pages` on `chrome-devtools`.
2. If Chrome is not running yet, launch Chrome or ask the user to open Chrome (with `chrome://inspect/#remote-debugging` enabled).
3. If Chrome displays the native **"Allow remote debugging?"** confirmation banner, ask the user to click **Allow** (or use an available desktop accessibility tool if the user requested unattended operation).

### Microsoft Edge (`--browserUrl http://127.0.0.1:9222`)
When `list_pages` on `edge-devtools` fails because Edge is not running with CDP:
1. **Windows**:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\ensure_edge_cdp.ps1 -Port 9222
   ```
2. **macOS / Linux**:
   ```bash
   ./scripts/ensure_browser_cdp.sh --browser edge --port 9222
   ```
3. Retry `list_pages` immediately. The launcher uses a dedicated persistent `EdgeProfile`, which avoids Chromium/Edge 136+ default-profile restrictions and Startup Boost traps.

---

## 3. CDP Control vs. Desktop UI Automation

| Dimension | CDP (`chrome-devtools-mcp`) | Desktop UI Automation |
| :--- | :--- | :--- |
| **Mechanism** | Direct DOM / Accessibility Tree via CDP | Screen capture / OS Accessibility / cursor input |
| **Mouse Cursor** | **Never moves or blocks physical mouse** | Moves system cursor on screen |
| **Resilience** | Unaffected by occluded windows, scrolling, or DPI | Sensitive to focus, scrolling, and window bounds |
| **Scope** | All in-page navigation, clicks, forms, and extraction | Native OS dialogs ("Save As" / permission prompts) |

---

## 4. Tab Lifecycle & Hygiene

1. **Reuse First**: Always call `list_pages` before opening a new tab. If a tab with the target URL/domain already exists, call `select_page` and reuse it.
2. **Close Temporary Tabs**: If you call `new_page` for a temporary lookup or extraction, track its `pageId` and call `close_page` when finished.
3. **Lock Context**: When multiple tabs are open, verify the active target with `select_page` before interacting.

---

## 5. Low-Token Data Extraction

- **Avoid giant snapshots on large pages**: Calling `take_snapshot` on long search results, tables, or feeds can dump thousands of lines into context.
- **Prefer `evaluate_script` for structured JSON**:
  ```javascript
  () => Array.from(document.querySelectorAll('.result-item, .search-result')).map(el => ({
    title: el.querySelector('h3, .title')?.innerText?.trim(),
    link: el.querySelector('a')?.href,
    desc: el.querySelector('.abstract, .snippet')?.innerText?.trim()
  }))
  ```
- **Infinite Scroll / Virtual Lists**: Trigger smooth scrolling via `evaluate_script` (`window.scrollBy({ top: 1000, behavior: 'smooth' })`), wait 1–2 seconds for network responses, then re-query the DOM.

---

## 6. Modern SPA Async Waiting (Anti-Race Condition)

In React, Vue, Next.js, and similar SPAs, clicks often trigger asynchronous partial re-renders:
1. **Do not snapshot immediately after clicking**: You may capture stale pre-update DOM.
2. **Wait explicitly**:
   - Use `wait_for` for expected text or elements, or poll in `evaluate_script`:
     ```javascript
     () => new Promise((resolve) => {
       const check = () => {
         if (document.querySelector('.success-message') || !document.querySelector('.loading-spinner')) {
           resolve(true);
         } else {
           setTimeout(check, 300);
         }
       };
       check();
     })
     ```

---

## 7. Human-in-the-Loop Verification & Auth Boundaries

Agents must respect authentication and anti-bot boundaries:
- **CAPTCHAs & Anti-Bot Gates** (e.g., Turnstile, reCAPTCHA, hCaptcha, slider/image puzzles, proof-of-work challenges):
  - **Pause immediately** and do not attempt to solve, click through, or bypass them.
  - Notify the user clearly that a verification check is waiting in the visible browser window and resume once the user confirms it is completed.
- **External Credentials & High-Risk Actions** (SMS/email OTP codes, QR-code logins, MFA/hardware keys, payment confirmations):
  - Never guess or fabricate credentials; pause and ask the user to complete the step directly in the browser.

---

## 8. Special Formats & Escape Hatches

1. **Built-in PDF Viewer**:
   - Chrome/Edge's PDF viewer renders inside `<embed type="application/pdf">`, which has no HTML DOM.
   - Extract the PDF URL via `evaluate_script` (and `document.cookie` if authenticated), download it cleanly via a local script (`httpx`/`requests`), and parse text with `PyMuPDF` (`fitz`) instead of trying to scrape the viewer.
2. **Native OS "Save As" Dialogs**:
   - Configure downloads to save automatically to the user's default `Downloads` folder whenever possible, and monitor `~/Downloads` (or `%USERPROFILE%\Downloads`) for completion.
3. **Nested Iframes**:
   - Check `take_snapshot` for exposed iframe nodes first; if inaccessible, inspect same-origin frames via `evaluate_script`:
     ```javascript
     () => document.querySelector('iframe')?.contentDocument?.querySelector('#target-input')?.value
     ```
4. **Non-Essential Cookie / Modal Cleanup**:
   - When cookie consent banners or promotional overlays block page elements, dismiss them via `click` or `evaluate_script` before proceeding.
