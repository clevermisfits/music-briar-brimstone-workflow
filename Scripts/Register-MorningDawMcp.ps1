#Requires -Version 7.0
<#
.SYNOPSIS
    Registers MorningDAW's built-in MCP server with Claude Code and/or Antigravity (user scope),
    reading the port and token from MorningDAW's own settings so the token is never typed or shown.

.DESCRIPTION
    MorningDAW serves MCP over HTTP at http://127.0.0.1:<port>/mcp and requires the header
    "Authorization: Bearer <token>". Turn the server on first: open the MCP page with the plug button
    along the bottom of the Browser (right-hand panel) and switch on "Enable MCP server" (and "Allow
    edits" for the DawPrompts). Preferences > MCP changes the port.

    This script reads the port and token from MorningDAW's settings folder and registers "morningdaw":
    - Claude Code (`-Target Claude` or `All`): replaces any existing user-scope registration via
      `claude mcp add --scope user --transport http morningdaw http://127.0.0.1:<port>/mcp --header "Authorization: Bearer <token>"`.
    - Antigravity (`-Target Antigravity` or `All`): updates `mcpServers.morningdaw` in
      `$HOME\.gemini\config\mcp_config.json`.

    Re-run this script after "New token" or a port change. Run it yourself in a terminal; it prints
    the registration details with the token masked.

.PARAMETER Target
    Which client(s) to register with: `All` (default), `Claude`, or `Antigravity`.

.PARAMETER WhatIf
    Show what would run (token masked) without changing anything.

.EXAMPLE
    pwsh -File Scripts/Register-MorningDawMcp.ps1 -WhatIf

.EXAMPLE
    pwsh -File Scripts/Register-MorningDawMcp.ps1

.EXAMPLE
    pwsh -File Scripts/Register-MorningDawMcp.ps1 -Target Antigravity
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('All', 'Claude', 'Antigravity')]
    [string]$Target = 'All'
)

$ErrorActionPreference = 'Stop'

$settings = Join-Path $env:APPDATA 'Morningdew Media\Morningdew MorningDAW\Settings'
function Read-Pref { param([string]$Name) $p = Join-Path $settings "$Name.txt"; if (Test-Path -LiteralPath $p) { (Get-Content -LiteralPath $p -Raw).Trim() } else { '' } }

if (-not (Test-Path -LiteralPath $settings)) { throw "MorningDAW settings folder not found: $settings. Open MorningDAW once first." }

$enabled = Read-Pref 'pref_mcp_enabled'
$port = Read-Pref 'pref_mcp_port'
$token = Read-Pref 'pref_mcp_token'
if ($port -notmatch '^\d{2,5}$') { throw "MorningDAW's MCP port setting is missing or invalid ('$port'). Check Preferences > MCP." }
if (-not $token) { throw "MorningDAW has no MCP token yet. Open the MCP page (plug button under the Browser) and turn on Enable MCP server." }

$url = "http://127.0.0.1:$port/mcp"
$masked = '*' * 8 + $token.Substring([Math]::Max(0, $token.Length - 4))
Write-Host "MorningDAW MCP: $url  (token $masked, from MorningDAW settings)"
if ($enabled -ne '1') { Write-Host 'WARNING: Enable MCP server is off in MorningDAW. Registration works, but it will not connect until you turn it on.' -ForegroundColor Yellow }
elseif (-not (Get-NetTCPConnection -State Listen -LocalPort ([int]$port) -ErrorAction SilentlyContinue)) {
    Write-Host "WARNING: nothing is listening on port $port. Is MorningDAW open?" -ForegroundColor Yellow
}

if ($Target -in 'All', 'Claude') {
    $claudeCmd = Get-Command claude -CommandType Application -ErrorAction SilentlyContinue
    if (-not $claudeCmd) {
        if ($Target -eq 'Claude') { throw 'The claude CLI is not on PATH.' }
        Write-Host 'Skipping Claude Code: claude CLI is not on PATH.' -ForegroundColor Yellow
    }
    else {
        Write-Host "Command: claude mcp add --scope user --transport http morningdaw $url --header `"Authorization: Bearer $masked`""
        if ($PSCmdlet.ShouldProcess('Claude Code user config', 'register the morningdaw MCP server')) {
            $null = & claude mcp get morningdaw 2>&1
            if ($LASTEXITCODE -eq 0) {
                Write-Host 'Replacing the existing morningdaw registration in Claude Code.'
                & claude mcp remove morningdaw --scope user 2>&1 | Out-Null
            }
            # The header goes last: --header takes several values and would swallow the name and URL.
            & claude mcp add --scope user --transport http morningdaw $url --header "Authorization: Bearer $token" 2>&1 |
                ForEach-Object { "$_".Replace($token, $masked) } | Write-Host
            if ($LASTEXITCODE -ne 0) { throw "claude mcp add failed (exit $LASTEXITCODE)." }

            Write-Host ''
            & claude mcp list 2>&1 | Where-Object { "$_" -match 'morningdaw' } | ForEach-Object { "$_".Replace($token, $masked) } | Write-Host
            Write-Host 'Start a new Claude Code session to use the morningdaw tools (servers load when a session starts).' -ForegroundColor Green
        }
    }
}

if ($Target -in 'All', 'Antigravity') {
    $agyConfigPath = Join-Path $HOME '.gemini\config\mcp_config.json'
    Write-Host "Antigravity MCP config: $agyConfigPath (morningdaw -> $url, token $masked)"
    if ($PSCmdlet.ShouldProcess($agyConfigPath, 'register the morningdaw MCP server')) {
        $agyDir = Split-Path -Parent $agyConfigPath
        if (-not (Test-Path -LiteralPath $agyDir)) { New-Item -ItemType Directory -Path $agyDir -Force | Out-Null }

        if (Test-Path -LiteralPath $agyConfigPath) {
            $cfg = Get-Content -LiteralPath $agyConfigPath -Raw | ConvertFrom-Json -AsHashtable -Depth 20
            if (-not $cfg) { $cfg = [ordered]@{} }
        }
        else {
            $cfg = [ordered]@{}
        }

        if (-not $cfg.Contains('mcpServers') -or -not ($cfg['mcpServers'] -is [System.Collections.IDictionary])) {
            $cfg['mcpServers'] = [ordered]@{}
        }

        $cfg['mcpServers']['morningdaw'] = [ordered]@{
            url     = $url
            headers = [ordered]@{
                Authorization = "Bearer $token"
            }
        }

        $cfg | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $agyConfigPath -Encoding utf8NoBOM
        Write-Host 'Updated Antigravity MCP config. Start a new Antigravity session to use the morningdaw tools.' -ForegroundColor Green
    }
}
