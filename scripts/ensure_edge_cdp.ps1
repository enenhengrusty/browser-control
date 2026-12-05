<#
.SYNOPSIS
Safely launch or connect to Microsoft Edge with Chrome DevTools Protocol (CDP) enabled
using a dedicated persistent profile (zero-prompt mode).

.DESCRIPTION
Chromium 136+ blocks --remote-debugging-port on the default User Data directory, and
Edge's "Startup Boost" keeps background msedge.exe processes alive without a debug port.
Using a dedicated persistent profile directory solves both issues cleanly without killing
your existing Edge windows. If -UseDefaultProfile is explicitly specified, orphaned
background-only msedge.exe processes are cleaned up unless -NoRestart is set.
#>
[CmdletBinding()]
param(
    [int]$Port = 9222,
    [string]$UserDataDir = "$env:LOCALAPPDATA\BrowserControl\EdgeProfile",
    [switch]$UseDefaultProfile,
    [switch]$NoRestart
)

$ErrorActionPreference = "Stop"

function Resolve-EdgeExecutable {
    $cmd = Get-Command msedge.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }

    $candidates = @(
        "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe",
        "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
        "$env:LocalAppData\Microsoft\Edge\Application\msedge.exe"
    )
    foreach ($candidate in $candidates) {
        if ($candidate -and (Test-Path $candidate)) {
            return $candidate
        }
    }
    return $null
}

function Get-CdpVersionInfo {
    param([int]$TargetPort)
    try {
        $resp = Invoke-RestMethod -Uri "http://127.0.0.1:$TargetPort/json/version" -TimeoutSec 2 -ErrorAction Stop
        if ($resp -and $resp.webSocketDebuggerUrl) {
            return $resp
        }
    } catch {
        return $null
    }
    return $null
}

if ($UseDefaultProfile) {
    Write-Warning "[Edge CDP Loader] -UseDefaultProfile specified. Chromium/Edge 136+ blocks --remote-debugging-port on the default profile."
    $UserDataDir = ""
}

Write-Host "[Edge CDP Loader] Checking CDP endpoint on port $Port ..." -ForegroundColor Cyan
$existing = Get-CdpVersionInfo -TargetPort $Port
if ($existing) {
    Write-Host "[Edge CDP Loader] CDP endpoint http://127.0.0.1:$Port is already ready ($($existing.Browser))." -ForegroundColor Green
    exit 0
}

$edgePath = Resolve-EdgeExecutable
if (-not $edgePath) {
    Write-Error "[Edge CDP Loader] Microsoft Edge (msedge.exe) not found on this system."
    exit 1
}

if ($UseDefaultProfile -and -not $NoRestart) {
    $allEdge = Get-Process msedge -ErrorAction SilentlyContinue
    if ($allEdge) {
        $visibleEdge = $allEdge | Where-Object { $_.MainWindowHandle -ne 0 }
        if (-not $visibleEdge) {
            Write-Host "[Edge CDP Loader] Detected background-only Edge processes (Startup Boost). Cleaning up..." -ForegroundColor Yellow
            Stop-Process -Name msedge -Force -ErrorAction SilentlyContinue
            Start-Sleep -Milliseconds 800
        } else {
            Write-Warning "[Edge CDP Loader] Visible Edge windows are already running without port $Port. Omit -UseDefaultProfile to run an isolated persistent profile alongside them."
        }
    }
}

if ($UserDataDir) {
    New-Item -ItemType Directory -Force -Path $UserDataDir | Out-Null
}

$argsList = @(
    "--remote-debugging-port=$Port",
    "--remote-allow-origins=*",
    "--no-first-run",
    "--no-default-browser-check"
)
if ($UserDataDir) {
    $argsList += "--user-data-dir=`"$UserDataDir`""
}

function Start-DetachedProcess {
    param(
        [string]$Executable,
        [string[]]$Arguments
    )
    $cmdLine = "`"$Executable`" " + ($Arguments -join " ")
    try {
        $res = Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{ CommandLine = $cmdLine } -ErrorAction Stop
        if ($res.ReturnValue -eq 0) {
            return
        }
        Write-Warning "[Edge CDP Loader] Win32_Process.Create returned $($res.ReturnValue); falling back to Start-Process."
    } catch {
        Write-Warning "[Edge CDP Loader] Win32_Process.Create unavailable ($($_.Exception.Message)); falling back to Start-Process."
    }
    Start-Process -FilePath $Executable -ArgumentList $Arguments
}

Write-Host "[Edge CDP Loader] Starting Edge: $edgePath $($argsList -join ' ')" -ForegroundColor Cyan
Start-DetachedProcess -Executable $edgePath -Arguments $argsList

$maxRetries = 20
for ($i = 0; $i -lt $maxRetries; $i++) {
    Start-Sleep -Milliseconds 500
    $info = Get-CdpVersionInfo -TargetPort $Port
    if ($info) {
        Write-Host "[Edge CDP Loader] Edge CDP is ready at http://127.0.0.1:$Port ($($info.Browser))!" -ForegroundColor Green
        exit 0
    }
}

Write-Error "[Edge CDP Loader] Timeout waiting for Edge CDP port $Port. Ensure no other instance is locking '$UserDataDir' without debugging enabled."
exit 1
