# Shared helpers for the studio scripts. Import with:
#   Import-Module (Join-Path $PSScriptRoot 'StudioCommon.psm1') -Force

$script:RepoRoot = Split-Path -Parent $PSScriptRoot

function Get-StudioRepoRoot {
    $script:RepoRoot
}

function Get-StudioConfigPath {
    Join-Path $script:RepoRoot 'studio.config.local.json'
}

function Get-StudioConfig {
    # Loads studio.config.local.json, or throws with the command that creates it.
    [CmdletBinding()]
    param()
    $path = Get-StudioConfigPath
    if (-not (Test-Path -LiteralPath $path)) {
        $example = Join-Path $script:RepoRoot 'studio.config.example.json'
        throw ("studio.config.local.json not found in $script:RepoRoot.`n" +
               "Create it from the template, then replace every <placeholder> with a real path:`n" +
               "    Copy-Item '$example' '$path'")
    }
    try {
        Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
    }
    catch {
        throw "studio.config.local.json is not valid JSON: $($_.Exception.Message)"
    }
}

function Get-StudioConfigValue {
    # Returns a config value, or $null when the key is absent (safe under StrictMode).
    param(
        [Parameter(Mandatory)]$Config,
        [Parameter(Mandatory)][string]$Key
    )
    $prop = $Config.PSObject.Properties[$Key]
    if ($prop) { $prop.Value } else { $null }
}

function Resolve-StudioPath {
    # Expands %VARS% and resolves relative paths against the repo root.
    param([string]$Value)
    if ([string]::IsNullOrWhiteSpace($Value)) { return $null }
    $expanded = [Environment]::ExpandEnvironmentVariables($Value)
    if ([System.IO.Path]::IsPathRooted($expanded)) { return $expanded }
    Join-Path $script:RepoRoot $expanded
}

function Set-StudioConfigValue {
    # Adds or replaces one key in studio.config.local.json, keeping the other keys and their order.
    param(
        [Parameter(Mandatory)][string]$Key,
        [AllowEmptyString()][string]$Value
    )
    $path = Get-StudioConfigPath
    $config = Get-StudioConfig
    if ($config.PSObject.Properties[$Key]) { $config.$Key = $Value }
    else { $config | Add-Member -NotePropertyName $Key -NotePropertyValue $Value }
    $json = $config | ConvertTo-Json -Depth 10
    [System.IO.File]::WriteAllText($path, $json + [Environment]::NewLine, [System.Text.UTF8Encoding]::new($false))
}

function Get-ComfyModelsDir {
    # ComfyUiModelsDir when set (e.g. Comfy Desktop's shared models folder), else <ComfyUiRoot>\models.
    param([Parameter(Mandatory)]$Config)
    $configured = Resolve-StudioPath (Get-StudioConfigValue $Config 'ComfyUiModelsDir')
    if ($configured) { return $configured }
    Join-Path (Resolve-StudioPath $Config.ComfyUiRoot) 'models'
}

function Test-ComfyApi {
    # Returns ComfyUI's /system_stats object if the server answers, otherwise $null.
    param([Parameter(Mandatory)][string]$Url, [int]$TimeoutSec = 5)
    try { Invoke-RestMethod -Uri ($Url.TrimEnd('/') + '/system_stats') -TimeoutSec $TimeoutSec }
    catch { $null }
}

function Invoke-NativeCommand {
    # Runs an executable and throws if it exits non-zero.
    param(
        [Parameter(Mandatory)][string]$FilePath,
        [string[]]$ArgumentList = @()
    )
    & $FilePath @ArgumentList
    if ($LASTEXITCODE -ne 0) {
        throw "Command failed (exit $LASTEXITCODE): $FilePath $($ArgumentList -join ' ')"
    }
}

# ---------------------------------------------------------------------------------------------
# ComfyUI API helpers (PowerShell 7: they use ConvertFrom-Json -AsHashtable and Invoke-RestMethod -Form)

function Assert-ComfyServer {
    # Returns /system_stats, or throws with how to start ComfyUI.
    param([Parameter(Mandatory)][string]$Url)
    $stats = Test-ComfyApi $Url
    if (-not $stats) {
        throw ("ComfyUI is not answering at $Url. Start Comfy Desktop, or run:`n" +
               "    pwsh -File Scripts/Start-ComfyHeadless.ps1")
    }
    $stats
}

function Import-ComfyWorkflow {
    # Loads an API-format workflow as nested ordered hashtables, ready to edit and submit.
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { throw "Workflow not found: $Path" }
    Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json -AsHashtable -Depth 50
}

function Find-ComfyNode {
    # Returns the id of the single node whose _meta.title equals -Title.
    param([Parameter(Mandatory)]$Workflow, [Parameter(Mandatory)][string]$Title)
    $ids = @($Workflow.Keys | Where-Object { $Workflow[$_]['_meta'] -and $Workflow[$_]['_meta']['title'] -eq $Title })
    if ($ids.Count -ne 1) { throw "Expected one node titled '$Title' in the workflow, found $($ids.Count)." }
    $ids[0]
}

function Invoke-ComfyFree {
    # Asks ComfyUI to unload models and free VRAM before the next job (applied when that job starts).
    param([Parameter(Mandatory)][string]$Url)
    $body = @{ unload_models = $true; free_memory = $true } | ConvertTo-Json
    $null = Invoke-RestMethod -Method Post -Uri ($Url.TrimEnd('/') + '/free') -Body $body -ContentType 'application/json'
}

function Submit-ComfyPrompt {
    # Queues a workflow; returns the prompt_id. Shows ComfyUI's validation errors if it is rejected.
    param([Parameter(Mandatory)][string]$Url, [Parameter(Mandatory)]$Workflow, [string]$ClientId = [guid]::NewGuid().ToString())
    $body = @{ prompt = $Workflow; client_id = $ClientId } | ConvertTo-Json -Depth 50
    try {
        $r = Invoke-RestMethod -Method Post -Uri ($Url.TrimEnd('/') + '/prompt') -Body $body -ContentType 'application/json'
    }
    catch {
        $detail = if ($_.ErrorDetails -and $_.ErrorDetails.Message) { $_.ErrorDetails.Message } else { $_.Exception.Message }
        throw "ComfyUI rejected the workflow:`n$detail"
    }
    $r.prompt_id
}

function Wait-ComfyPrompt {
    # Polls /history until the prompt finishes; returns its history entry. Throws on error or timeout.
    param(
        [Parameter(Mandatory)][string]$Url,
        [Parameter(Mandatory)][string]$PromptId,
        [int]$TimeoutSec = 1800,
        [string]$Activity = 'ComfyUI job'
    )
    $base = $Url.TrimEnd('/')
    $start = Get-Date
    while ($true) {
        $entry = (Invoke-RestMethod -Uri "$base/history/$PromptId" -TimeoutSec 30).$PromptId
        if ($entry -and $entry.status -and $entry.status.completed) { break }
        if ($entry -and $entry.status -and $entry.status.status_str -eq 'error') { break }
        $elapsed = [int]((Get-Date) - $start).TotalSeconds
        if ($elapsed -gt $TimeoutSec) { throw "$Activity did not finish within $TimeoutSec s (prompt $PromptId)." }
        Write-Progress -Activity $Activity -Status "running for $elapsed s"
        Start-Sleep -Seconds 2
    }
    Write-Progress -Activity $Activity -Completed
    if ($entry.status.status_str -ne 'success') {
        $errors = @($entry.status.messages | Where-Object { $_[0] -eq 'execution_error' } | ForEach-Object {
            "node $($_[1].node_id) ($($_[1].node_type)): $($_[1].exception_message)" })
        throw "$Activity failed (prompt $PromptId):`n" + ($errors -join "`n")
    }
    $entry
}

function Get-ComfyOutputFiles {
    # Lists the audio files a finished prompt reported, as objects with NodeId and Path.
    param([Parameter(Mandatory)]$History, [Parameter(Mandatory)][string]$OutputDir)
    foreach ($prop in $History.outputs.PSObject.Properties) {
        foreach ($a in @($prop.Value.audio)) {
            if (-not $a -or -not $a.filename) { continue }
            $sub = if ($a.subfolder) { $a.subfolder } else { '' }
            [pscustomobject]@{ NodeId = $prop.Name; Path = Join-Path (Join-Path $OutputDir $sub) $a.filename }
        }
    }
}

function Send-ComfyUpload {
    # Uploads a file into ComfyUI's input folder; returns the 'subfolder/name' that LoadAudio expects.
    param([Parameter(Mandatory)][string]$Url, [Parameter(Mandatory)][string]$Path, [string]$Subfolder = 'music-briar-brimstone')
    $form = @{ image = Get-Item -LiteralPath $Path; type = 'input'; subfolder = $Subfolder; overwrite = 'true' }
    $r = Invoke-RestMethod -Method Post -Uri ($Url.TrimEnd('/') + '/upload/image') -Form $form
    if ($r.subfolder) { "$($r.subfolder)/$($r.name)" } else { $r.name }
}

function Get-AudioStreamInfo {
    # ffprobe summary of an audio file's first stream.
    param([Parameter(Mandatory)][string]$Path)
    $json = & ffprobe -v error -select_streams a:0 -show_entries stream=codec_name,sample_fmt,sample_rate,channels,bits_per_sample -show_entries format=duration -of json $Path | Out-String
    if ($LASTEXITCODE -ne 0) { throw "ffprobe could not read $Path" }
    $p = $json | ConvertFrom-Json
    $s = $p.streams[0]
    [pscustomobject]@{
        Codec      = $s.codec_name
        SampleFmt  = $s.sample_fmt
        SampleRate = [int]$s.sample_rate
        Channels   = [int]$s.channels
        Bits       = [int]$s.bits_per_sample
        Duration   = [math]::Round([double]::Parse($p.format.duration, [System.Globalization.CultureInfo]::InvariantCulture), 3)
    }
}

function ConvertTo-StudioSlug {
    # 'My Song (v2)!' -> 'my-song-v2'
    param([Parameter(Mandatory)][string]$Text)
    $slug = ($Text.ToLowerInvariant() -replace '[^a-z0-9]+', '-').Trim('-')
    if (-not $slug) { throw "'$Text' has no letters or digits to make a folder name from." }
    if ($slug.Length -gt 60) { $slug = $slug.Substring(0, 60).TrimEnd('-') }
    $slug
}

function Find-SchemaComboValues {
    # Allowed values of a COMBO input in Workflows/node_schemas.json (empty if stripped or not a combo).
    param([Parameter(Mandatory)]$Schemas, [Parameter(Mandatory)][string]$ClassType, [Parameter(Mandatory)][string]$InputName)
    $node = $Schemas['nodes'][$ClassType]
    if (-not $node) { return @() }
    foreach ($section in 'required', 'optional') {
        if ($node['input'].Contains($section) -and $node['input'][$section].Contains($InputName)) {
            $spec = $node['input'][$section][$InputName]
            if ($spec[0] -is [System.Collections.IList] -and $spec[0] -isnot [string]) { return @($spec[0]) }
            if ($spec[0] -eq 'COMBO' -and $spec.Count -gt 1 -and $spec[1].Contains('options')) { return @($spec[1]['options']) }
        }
    }
    @()
}

Export-ModuleMember -Function Get-StudioRepoRoot, Get-StudioConfigPath, Get-StudioConfig, Get-StudioConfigValue,
    Resolve-StudioPath, Set-StudioConfigValue, Get-ComfyModelsDir, Test-ComfyApi, Invoke-NativeCommand,
    Assert-ComfyServer, Import-ComfyWorkflow, Find-ComfyNode, Invoke-ComfyFree, Submit-ComfyPrompt, Wait-ComfyPrompt,
    Get-ComfyOutputFiles, Send-ComfyUpload, Get-AudioStreamInfo, ConvertTo-StudioSlug, Find-SchemaComboValues
