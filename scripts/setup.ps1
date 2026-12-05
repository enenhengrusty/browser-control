<#
.SYNOPSIS
One-command setup wizard for Browser Control on Windows.

.DESCRIPTION
Detects Google Chrome and Microsoft Edge, configures MCP server entries safely
(backing up any existing MCP config to .bak), and prepares launch shortcuts:
- Google Chrome defaults to --auto-connect (attaches directly to your real logged-in Chrome).
  Pass -ChromeMode dedicated to use an isolated zero-prompt persistent profile instead.
- Microsoft Edge uses --browserUrl with a dedicated persistent EdgeProfile (required by
  Chromium/Edge 136+ and avoids Startup Boost conflicts).
#>
[CmdletBinding()]
param(
    [ValidateSet("chrome", "edge", "both", "prompt")]
    [string]$Browser = "prompt",
    [ValidateSet("auto-connect", "dedicated")]
    [string]$ChromeMode = "auto-connect",
    [int]$ChromePort = 9222,
    [int]$EdgePort = 0,
    [string]$ProfileRoot = "$env:LOCALAPPDATA\BrowserControl",
    [string]$McpConfigPath = "",
    [switch]$NoShortcut,
    [switch]$Launch,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"

function Resolve-ChromeExecutable {
    $cmd = Get-Command chrome.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $candidates = @(
        "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
        "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
        "$env:LocalAppData\Google\Chrome\Application\chrome.exe"
    )
    foreach ($c in $candidates) {
        if ($c -and (Test-Path $c)) { return $c }
    }
    return $null
}

function Resolve-EdgeExecutable {
    $cmd = Get-Command msedge.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $candidates = @(
        "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe",
        "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
        "$env:LocalAppData\Microsoft\Edge\Application\msedge.exe"
    )
    foreach ($c in $candidates) {
        if ($c -and (Test-Path $c)) { return $c }
    }
    return $null
}

function New-AgentShortcut {
    param(
        [string]$ShortcutPath,
        [string]$TargetExe,
        [int]$Port,
        [string]$ProfileDir,
        [string]$Description
    )
    $wsh = New-Object -ComObject WScript.Shell
    $shortcut = $wsh.CreateShortcut($ShortcutPath)
    $shortcut.TargetPath = $TargetExe
    $shortcut.Arguments = "--remote-debugging-port=$Port --user-data-dir=`"$ProfileDir`" --remote-allow-origins=* --no-first-run --no-default-browser-check"
    $shortcut.WorkingDirectory = Split-Path -Parent $TargetExe
    $shortcut.IconLocation = "$TargetExe,0"
    $shortcut.Description = $Description
    $shortcut.Save()
}

Write-Host "=== Browser Control Setup ===" -ForegroundColor Cyan

# 1. Check Node.js & npx
$nodeCmd = Get-Command node -ErrorAction SilentlyContinue
$npxCmd = Get-Command npx.cmd -ErrorAction SilentlyContinue
if (-not $npxCmd) {
    $npxCmd = Get-Command npx -ErrorAction SilentlyContinue
}
if (-not $nodeCmd -or -not $npxCmd) {
    Write-Warning "Node.js / npx not found on PATH. Install Node.js LTS from https://nodejs.org/ before starting the MCP server."
} else {
    $nodeVer = & $nodeCmd.Source -v 2>$null
    Write-Host "[OK] Node.js detected: $nodeVer ($($npxCmd.Source))" -ForegroundColor Green
}

# 2. Detect browsers
$chromeExe = Resolve-ChromeExecutable
$edgeExe = Resolve-EdgeExecutable

Write-Host ("Detected Google Chrome : " + ($(if ($chromeExe) { $chromeExe } else { "Not found" })))
Write-Host ("Detected Microsoft Edge: " + ($(if ($edgeExe) { $edgeExe } else { "Not found" })))

if ($Browser -eq "prompt") {
    Write-Host ""
    Write-Host "Which browser(s) do you want to configure?" -ForegroundColor Yellow
    Write-Host "  [1] Google Chrome (uses your real logged-in Chrome via --auto-connect)"
    Write-Host "  [2] Microsoft Edge (persistent Agent-Ready profile via --browserUrl)"
    Write-Host "  [3] Both Chrome and Edge"
    $choice = Read-Host "Enter choice (1/2/3, default 1)"
    switch ($choice.Trim()) {
        "2" { $Browser = "edge" }
        "3" { $Browser = "both" }
        default { $Browser = "chrome" }
    }
}

$useChrome = ($Browser -eq "chrome" -or $Browser -eq "both")
$useEdge = ($Browser -eq "edge" -or $Browser -eq "both")

if ($EdgePort -eq 0) {
    if ($useChrome -and $useEdge -and $ChromeMode -eq "dedicated" -and $ChromePort -eq 9222) {
        $EdgePort = 9223
    } else {
        $EdgePort = 9222
    }
}

if ($useChrome -and -not $chromeExe) {
    Write-Warning "Google Chrome was selected, but chrome.exe was not found."
}
if ($useEdge -and -not $edgeExe) {
    Write-Warning "Microsoft Edge was selected, but msedge.exe was not found. Skipping Edge shortcut creation."
}

$desktopDir = [Environment]::GetFolderPath("Desktop")
$selectedServers = [ordered]@{}

# 3. Configure Chrome
if ($useChrome) {
    if ($ChromeMode -eq "auto-connect") {
        Write-Host "[OK] Chrome mode: --auto-connect (attaches to your everyday logged-in Chrome)" -ForegroundColor Green
        $selectedServers["chrome-devtools"] = [ordered]@{
            command = "npx.cmd"
            args    = @(
                "-y",
                "chrome-devtools-mcp@latest",
                "--auto-connect",
                "--no-usage-statistics"
            )
        }
    } else {
        $chromeProfile = Join-Path $ProfileRoot "ChromeProfile"
        if ($DryRun) {
            Write-Host "[DryRun] Would create dedicated Chrome profile dir: $chromeProfile"
        } else {
            New-Item -ItemType Directory -Force -Path $chromeProfile | Out-Null
            Write-Host "[OK] Chrome dedicated persistent profile: $chromeProfile" -ForegroundColor Green
        }

        if (-not $NoShortcut -and $chromeExe) {
            $lnk = Join-Path $desktopDir "Chrome (Agent Ready).lnk"
            if ($DryRun) {
                Write-Host "[DryRun] Would create shortcut: $lnk (port $ChromePort)"
            } else {
                New-AgentShortcut -ShortcutPath $lnk -TargetExe $chromeExe -Port $ChromePort -ProfileDir $chromeProfile -Description "Launch Google Chrome with CDP enabled on port $ChromePort (Dedicated Persistent Profile)"
                Write-Host "[OK] Desktop shortcut created: $lnk" -ForegroundColor Green
            }
        }

        $selectedServers["chrome-devtools"] = [ordered]@{
            command = "npx.cmd"
            args    = @(
                "-y",
                "chrome-devtools-mcp@latest",
                "--browserUrl",
                "http://127.0.0.1:$ChromePort",
                "--no-usage-statistics"
            )
        }
    }
}

# 4. Configure Edge
if ($useEdge) {
    $edgeProfile = Join-Path $ProfileRoot "EdgeProfile"
    if ($DryRun) {
        Write-Host "[DryRun] Would create Edge profile dir: $edgeProfile"
    } else {
        New-Item -ItemType Directory -Force -Path $edgeProfile | Out-Null
        Write-Host "[OK] Edge persistent profile: $edgeProfile" -ForegroundColor Green
    }

    if (-not $NoShortcut -and $edgeExe) {
        $lnk = Join-Path $desktopDir "Edge (Agent Ready).lnk"
        if ($DryRun) {
            Write-Host "[DryRun] Would create shortcut: $lnk (port $EdgePort)"
        } else {
            New-AgentShortcut -ShortcutPath $lnk -TargetExe $edgeExe -Port $EdgePort -ProfileDir $edgeProfile -Description "Launch Microsoft Edge with CDP enabled on port $EdgePort (Persistent Profile)"
            Write-Host "[OK] Desktop shortcut created: $lnk" -ForegroundColor Green
        }
    }

    $selectedServers["edge-devtools"] = [ordered]@{
        command = "npx.cmd"
        args    = @(
            "-y",
            "chrome-devtools-mcp@latest",
            "--browserUrl",
            "http://127.0.0.1:$EdgePort",
            "--no-usage-statistics"
        )
    }
}

# 5. Build MCP JSON snippet & optionally merge into McpConfigPath
$snippetObj = [ordered]@{
    mcpServers = $selectedServers
}
$snippetJson = $snippetObj | ConvertTo-Json -Depth 10

if ($McpConfigPath) {
    if ($DryRun) {
        Write-Host "[DryRun] Would merge MCP server config into: $McpConfigPath"
    } else {
        $parentDir = Split-Path -Parent $McpConfigPath
        if ($parentDir -and -not (Test-Path $parentDir)) {
            New-Item -ItemType Directory -Force -Path $parentDir | Out-Null
        }

        if (Test-Path $McpConfigPath) {
            $backupPath = "$McpConfigPath.bak"
            Copy-Item -Path $McpConfigPath -Destination $backupPath -Force
            Write-Host "[OK] Backed up existing MCP config to: $backupPath" -ForegroundColor Green
            $raw = [System.IO.File]::ReadAllText($McpConfigPath, [System.Text.Encoding]::UTF8)
            if ([string]::IsNullOrWhiteSpace($raw)) {
                $rootObj = [PSCustomObject]@{}
            } else {
                $rootObj = $raw | ConvertFrom-Json
            }
        } else {
            $rootObj = [PSCustomObject]@{}
        }

        if (-not ($rootObj.PSObject.Properties.Name -contains "mcpServers") -or $null -eq $rootObj.mcpServers) {
            $rootObj | Add-Member -MemberType NoteProperty -Name "mcpServers" -Value ([PSCustomObject]@{}) -Force
        }

        foreach ($key in $selectedServers.Keys) {
            $serverVal = [PSCustomObject]@{
                command = $selectedServers[$key].command
                args    = $selectedServers[$key].args
            }
            $rootObj.mcpServers | Add-Member -MemberType NoteProperty -Name $key -Value $serverVal -Force
        }

        $mergedJson = $rootObj | ConvertTo-Json -Depth 10
        [System.IO.File]::WriteAllText($McpConfigPath, $mergedJson + "`n", [System.Text.UTF8Encoding]::new($false))
        Write-Host "[OK] Updated MCP config: $McpConfigPath" -ForegroundColor Green
    }
}

Write-Host ""
Write-Host "=== MCP Configuration Snippet ===" -ForegroundColor Cyan
Write-Host $snippetJson
Write-Host ""

# 6. Optional launch & verify for CDP-port browsers
if ($Launch -and -not $DryRun) {
    $scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
    if ($useChrome -and $ChromeMode -eq "dedicated" -and $chromeExe) {
        & (Join-Path $scriptDir "ensure_chrome_cdp.ps1") -Port $ChromePort -UserDataDir (Join-Path $ProfileRoot "ChromeProfile")
    }
    if ($useEdge -and $edgeExe) {
        & (Join-Path $scriptDir "ensure_edge_cdp.ps1") -Port $EdgePort -UserDataDir (Join-Path $ProfileRoot "EdgeProfile")
    }
}

Write-Host "=== Next Steps ===" -ForegroundColor Yellow
if ($useChrome -and $ChromeMode -eq "auto-connect") {
    Write-Host "[Chrome] 1. Open your everyday Google Chrome and go to: chrome://inspect/#remote-debugging"
    Write-Host "[Chrome] 2. Check 'Allow remote debugging' (one-time browser setting)."
    Write-Host "[Chrome] 3. Reload your AI client and click 'Allow' when Chrome asks to confirm the connection."
}
if ($useChrome -and $ChromeMode -eq "dedicated") {
    Write-Host "[Chrome] Open 'Chrome (Agent Ready)' on your Desktop and sign in / enable Google Sync once."
}
if ($useEdge) {
    Write-Host "[Edge]   Open 'Edge (Agent Ready)' on your Desktop and sign in / enable Microsoft Sync once."
}
Write-Host "Reload or restart your AI client so it picks up the updated MCP config."
