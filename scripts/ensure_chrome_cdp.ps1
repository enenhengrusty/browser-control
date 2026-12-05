<#
.SYNOPSIS
Safely launch or connect to Google Chrome with Chrome DevTools Protocol (CDP) enabled
using a dedicated persistent profile (zero-prompt mode).

.DESCRIPTION
Chromium 136+ blocks --remote-debugging-port on the default User Data directory.
Using a dedicated persistent profile directory avoids both that restriction and the
per-session "Allow remote debugging?" dialog triggered by --autoConnect.
#>
[CmdletBinding()]
param(
    [int]$Port = 9222,
    [string]$UserDataDir = "$env:LOCALAPPDATA\BrowserControl\ChromeProfile",
    [switch]$UseDefaultProfile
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
    Write-Warning "[Chrome CDP Loader] -UseDefaultProfile specified. Chromium 136+ blocks --remote-debugging-port on the default profile; consider omitting -UseDefaultProfile or using --autoConnect."
    $UserDataDir = ""
}

Write-Host "[Chrome CDP Loader] Checking CDP endpoint on port $Port ..." -ForegroundColor Cyan
$existing = Get-CdpVersionInfo -TargetPort $Port
if ($existing) {
    Write-Host "[Chrome CDP Loader] CDP endpoint http://127.0.0.1:$Port is already ready ($($existing.Browser))." -ForegroundColor Green
    exit 0
}

$chromePath = Resolve-ChromeExecutable
if (-not $chromePath) {
    Write-Error "[Chrome CDP Loader] Google Chrome (chrome.exe) not found on this system."
    exit 1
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
        Write-Warning "[Chrome CDP Loader] Win32_Process.Create returned $($res.ReturnValue); falling back to Start-Process."
    } catch {
        Write-Warning "[Chrome CDP Loader] Win32_Process.Create unavailable ($($_.Exception.Message)); falling back to Start-Process."
    }
    Start-Process -FilePath $Executable -ArgumentList $Arguments
}

Write-Host "[Chrome CDP Loader] Starting Chrome: $chromePath $($argsList -join ' ')" -ForegroundColor Cyan
Start-DetachedProcess -Executable $chromePath -Arguments $argsList

$maxRetries = 20
for ($i = 0; $i -lt $maxRetries; $i++) {
    Start-Sleep -Milliseconds 500
    $info = Get-CdpVersionInfo -TargetPort $Port
    if ($info) {
        Write-Host "[Chrome CDP Loader] Chrome CDP is ready at http://127.0.0.1:$Port ($($info.Browser))!" -ForegroundColor Green
        exit 0
    }
}

Write-Error "[Chrome CDP Loader] Timeout waiting for Chrome CDP port $Port. Ensure no other instance is locking '$UserDataDir' without debugging enabled."
exit 1
