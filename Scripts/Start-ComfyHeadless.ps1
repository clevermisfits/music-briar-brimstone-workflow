#Requires -Version 5.1
<#
.SYNOPSIS
    Starts ComfyUI without a window, waits until the API answers, and reports custom-node import failures.

.DESCRIPTION
    Launches <ComfyUiPython> main.py from <ComfyUiRoot> with the same model paths and input/output
    folders as your normal install (ComfyUiExtraModelPaths, ComfyUiInputDir, ComfyUiOutputDir in
    studio.config.local.json, all optional). Logs go to <MediaRoot>\Logs.

    ComfyUI is started through cmd.exe so it does not inherit this script's output handles;
    callers can capture or pipe this script's output without waiting for ComfyUI to exit.

    If a server already answers on the port, nothing is started.

    Exits 0 when the server is up with no import failures, 1 otherwise. ComfyUI keeps
    running afterwards; stop it with -Stop.

.PARAMETER Port
    Port to listen on. Defaults to the port in ComfyUiUrl. Use a different port (e.g. 8189)
    to run alongside Comfy Desktop.

.PARAMETER UserDirectory
    Separate ComfyUI user directory, so a second instance does not share Desktop's settings database.

.PARAMETER TimeoutSec
    How long to wait for the API to come up.

.PARAMETER Stop
    Stop the ComfyUI server listening on -Port instead of starting one. Only stops a process
    running this config's ComfyUI main.py.

.EXAMPLE
    pwsh -File Scripts/Start-ComfyHeadless.ps1 -Port 8189

.EXAMPLE
    pwsh -File Scripts/Start-ComfyHeadless.ps1 -Port 8189 -Stop
#>
[CmdletBinding()]
param(
    [int]$Port,
    [string]$UserDirectory,
    [int]$TimeoutSec = 600,
    [switch]$Stop
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'StudioCommon.psm1') -Force

$config = Get-StudioConfig
$comfyRoot = Resolve-StudioPath $config.ComfyUiRoot
$python = Resolve-StudioPath $config.ComfyUiPython
if (-not $Port) { $Port = ([uri]$config.ComfyUiUrl).Port }
$baseUrl = "http://127.0.0.1:$Port"

function Get-ComfyListener {
    # The process listening on the port, if it is a ComfyUI main.py from this install.
    $conn = Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $conn) { return $null }
    $proc = Get-CimInstance Win32_Process -Filter "ProcessId=$($conn.OwningProcess)"
    if ($proc -and $proc.CommandLine -match 'main\.py' -and $proc.ExecutablePath -and
        $proc.ExecutablePath.StartsWith((Split-Path -Parent $comfyRoot), [System.StringComparison]::OrdinalIgnoreCase)) {
        return $proc
    }
    # The venv launcher's child runs from the base interpreter; accept it when its parent is our python.
    if ($proc) {
        $parent = Get-CimInstance Win32_Process -Filter "ProcessId=$($proc.ParentProcessId)"
        if ($parent -and $parent.ExecutablePath -ieq $python -and $proc.CommandLine -match 'main\.py') { return $proc }
    }
    $null
}

# ------------------------------------------------------------------ stop
if ($Stop) {
    $listener = Get-ComfyListener
    if (-not $listener) {
        if (Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue) {
            Write-Host "Port $Port is in use by something that is not this ComfyUI install; not stopping it." -ForegroundColor Red
            exit 1
        }
        Write-Host "Nothing is listening on port $Port."
        exit 0
    }
    Stop-Process -Id $listener.ProcessId -Force
    Write-Host "Stopped ComfyUI on port $Port (pid $($listener.ProcessId))."
    exit 0
}

# ------------------------------------------------------------------ start
$running = Test-ComfyApi $baseUrl
if ($running) {
    Write-Host "ComfyUI is already running at $baseUrl (version $($running.system.comfyui_version)). Nothing started."
    exit 0
}

$arguments = [System.Collections.Generic.List[string]]::new()
$arguments.AddRange([string[]]@('-s', 'main.py', '--listen', '127.0.0.1', '--port', "$Port", '--disable-auto-launch'))
$optionalPaths = [ordered]@{
    ComfyUiExtraModelPaths = '--extra-model-paths-config'
    ComfyUiInputDir        = '--input-directory'
    ComfyUiOutputDir       = '--output-directory'
}
foreach ($key in $optionalPaths.Keys) {
    $value = Resolve-StudioPath (Get-StudioConfigValue $config $key)
    if ($value) { $arguments.Add($optionalPaths[$key]); $arguments.Add($value) }
}
if ($UserDirectory) {
    New-Item -ItemType Directory -Force -Path $UserDirectory | Out-Null
    $arguments.Add('--user-directory'); $arguments.Add((Resolve-Path -LiteralPath $UserDirectory).Path)
}

$logDir = Join-Path (Resolve-StudioPath $config.MediaRoot) 'Logs'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$outLog = Join-Path $logDir "comfyui-$Port-$stamp.out.log"
$errLog = Join-Path $logDir "comfyui-$Port-$stamp.err.log"

# cmd /c ""python" args > "out" 2> "err"": cmd strips the outer pair of quotes.
$quoted = $arguments | ForEach-Object { if ($_ -match '[\s&|<>^]') { '"' + $_ + '"' } else { $_ } }
$inner = '"' + $python + '" ' + ($quoted -join ' ') + ' > "' + $outLog + '" 2> "' + $errLog + '"'
$launcher = Start-Process -FilePath $env:ComSpec -ArgumentList "/d /c `"$inner`"" -WorkingDirectory $comfyRoot `
    -WindowStyle Hidden -PassThru
Write-Host "Starting ComfyUI on $baseUrl; waiting for the API..."

$deadline = (Get-Date).AddSeconds($TimeoutSec)
$stats = $null
while ((Get-Date) -lt $deadline) {
    if ($launcher.HasExited) { break }
    $stats = Test-ComfyApi $baseUrl -TimeoutSec 3
    if ($stats) { break }
    Start-Sleep -Seconds 3
}

$logText = @($outLog, $errLog | Where-Object { Test-Path -LiteralPath $_ } | ForEach-Object { Get-Content -LiteralPath $_ })
$failures = @($logText | Where-Object { $_ -match 'IMPORT FAILED|Cannot import .* module for custom nodes' })

Write-Host "Logs: $outLog"
Write-Host "      $errLog"
if (-not $stats) {
    $reason = if ($launcher.HasExited) { "exited with code $($launcher.ExitCode)" } else { "did not answer within $TimeoutSec s" }
    Write-Host "ComfyUI $reason." -ForegroundColor Red
    $logText | Select-Object -Last 30 | ForEach-Object { Write-Host "  $_" }
    exit 1
}

$listener = Get-ComfyListener
$pidText = if ($listener) { "pid $($listener.ProcessId)" } else { 'pid unknown' }
Write-Host "ComfyUI $($stats.system.comfyui_version) is up at $baseUrl ($pidText)." -ForegroundColor Green
if ($failures.Count -gt 0) {
    Write-Host "$($failures.Count) custom-node import failure(s):" -ForegroundColor Red
    $failures | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
    exit 1
}
Write-Host 'No custom-node import failures in the log.'
Write-Host "Stop it with: pwsh -File Scripts/Start-ComfyHeadless.ps1 -Port $Port -Stop"
exit 0
