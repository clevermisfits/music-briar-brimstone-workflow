#Requires -Version 5.1
<#
.SYNOPSIS
    Checks that this machine is ready to run the Briar & Brimstone pipeline.

.DESCRIPTION
    Loads studio.config.local.json from the repo root, then checks:
      - every configured path (MediaRoot and its subfolders, ComfyUI, models, exports, MorningDAW, Applio)
      - that MorningDAW's Projects folder and Export folder point at MediaRoot\MorningDAW_Projects
      - required tools on PATH (ffmpeg, git, claude) and the NVIDIA driver
      - ComfyUI's own Python, its torch build and CUDA
      - the ComfyUI API (skippable with -SkipApi)
      - .gitignore guardrails, and that no forbidden file is already tracked

    Prints a status table and exits 1 if any required check fails. WARN rows
    (optional software, server not running) do not fail the run.

.PARAMETER SkipApi
    Skip the ComfyUI API reachability check.

.EXAMPLE
    pwsh -File Scripts/Test-StudioEnv.ps1
#>
[CmdletBinding()]
param(
    [switch]$SkipApi
)

$ErrorActionPreference = 'Stop'

$RepoRoot    = Split-Path -Parent $PSScriptRoot
$ConfigPath  = Join-Path $RepoRoot 'studio.config.local.json'
$ExamplePath = Join-Path $RepoRoot 'studio.config.example.json'

$script:Results = [System.Collections.Generic.List[object]]::new()

function Add-CheckResult {
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][ValidateSet('PASS', 'WARN', 'FAIL')][string]$Status,
        [string]$Detail = ''
    )
    $script:Results.Add([pscustomobject]@{ Status = $Status; Check = $Name; Detail = $Detail })
}

function Resolve-StudioPath {
    # Expands %VARS% and resolves relative paths against the repo root.
    param([string]$Value)
    if ([string]::IsNullOrWhiteSpace($Value)) { return $null }
    $expanded = [Environment]::ExpandEnvironmentVariables($Value)
    if ([System.IO.Path]::IsPathRooted($expanded)) { return $expanded }
    return (Join-Path $RepoRoot $expanded)
}

function Test-ConfigPath {
    # Checks one config key. -Optional turns an empty value into WARN instead of FAIL.
    param(
        [Parameter(Mandatory)][string]$Key,
        [ValidateSet('Directory', 'File')][string]$Kind = 'Directory',
        [string]$MustContain,
        [switch]$Optional,
        [string]$MissingHint = ''
    )
    $raw = $Config.$Key
    if ($raw -match '^<.*>$') {
        Add-CheckResult $Key 'FAIL' "Still the template placeholder: $raw"
        return $null
    }
    $path = Resolve-StudioPath $raw
    if (-not $path) {
        if ($Optional) { Add-CheckResult $Key 'WARN' ("Not configured. $MissingHint".Trim()) }
        else { Add-CheckResult $Key 'FAIL' 'Empty in studio.config.local.json' }
        return $null
    }
    $type = if ($Kind -eq 'File') { 'Leaf' } else { 'Container' }
    if (-not (Test-Path -LiteralPath $path -PathType $type)) {
        Add-CheckResult $Key 'FAIL' "$Kind not found: $path"
        return $null
    }
    if ($MustContain -and -not (Test-Path -LiteralPath (Join-Path $path $MustContain))) {
        Add-CheckResult $Key 'FAIL' "$MustContain not found in $path"
        return $null
    }
    Add-CheckResult $Key 'PASS' $path
    return $path
}

# ---------------------------------------------------------------- config
if (-not (Test-Path -LiteralPath $ConfigPath)) {
    Write-Host "studio.config.local.json not found in $RepoRoot" -ForegroundColor Red
    Write-Host 'Create it from the template, then replace every <placeholder> with a real path:'
    Write-Host "    Copy-Item '$ExamplePath' '$ConfigPath'"
    exit 1
}

try {
    $Config = Get-Content -LiteralPath $ConfigPath -Raw | ConvertFrom-Json
}
catch {
    Write-Host "studio.config.local.json is not valid JSON: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "Compare it with $ExamplePath."
    exit 1
}

$requiredKeys = 'MediaRoot', 'ComfyUiRoot', 'ComfyUiUrl', 'ComfyUiPython', 'ComfyUiModelsDir',
                'ApplioRoot', 'RvcModelsDir', 'ComfyExportsDir', 'MorningDawRoot'
$presentKeys = @($Config.PSObject.Properties.Name)
$missingKeys = @($requiredKeys | Where-Object { $_ -notin $presentKeys })
if ($missingKeys.Count -gt 0) {
    Add-CheckResult 'Config keys' 'FAIL' ("Missing: {0}. See studio.config.example.json." -f ($missingKeys -join ', '))
}
else {
    Add-CheckResult 'Config keys' 'PASS' $ConfigPath
}

# ---------------------------------------------------------------- paths
$mediaRoot = Test-ConfigPath -Key 'MediaRoot'
if ($mediaRoot) {
    foreach ($sub in 'VoiceModels', 'RawVocals', 'Drafts', 'ComfyExports', 'MorningDAW_Projects') {
        $subPath = Join-Path $mediaRoot $sub
        if (Test-Path -LiteralPath $subPath -PathType Container) { Add-CheckResult "MediaRoot\$sub" 'PASS' $subPath }
        else { Add-CheckResult "MediaRoot\$sub" 'FAIL' "Missing folder: $subPath" }
    }
}

$null = Test-ConfigPath -Key 'ComfyUiRoot' -MustContain 'main.py'
$comfyPython = Test-ConfigPath -Key 'ComfyUiPython' -Kind File
$null = Test-ConfigPath -Key 'ComfyUiModelsDir'
$null = Test-ConfigPath -Key 'RvcModelsDir'
$null = Test-ConfigPath -Key 'ComfyExportsDir'
$null = Test-ConfigPath -Key 'ComfyUiExtraModelPaths' -Kind File -Optional -MissingHint 'Only needed when ComfyUI uses an extra_model_paths file (Comfy Desktop does).'
$null = Test-ConfigPath -Key 'ComfyUiInputDir' -Optional -MissingHint 'Defaults to <ComfyUiRoot>\input.'
$null = Test-ConfigPath -Key 'ComfyUiOutputDir' -Optional -MissingHint 'Defaults to <ComfyUiRoot>\output.'
$null = Test-ConfigPath -Key 'MorningDawRoot' -MustContain 'MorningDaw.exe' -Optional -MissingHint 'MorningDAW is needed for stage 3.'
# MorningDAW keeps its folders in its own settings (Preferences > Behaviour). Its default, Documents\MorningDaw\Projects,
# can sit in a synced OneDrive folder, so check both point at the gitignored workspace.
$dawSettings = Join-Path $env:APPDATA 'Morningdew Media\Morningdew MorningDAW\Settings'
if ($mediaRoot -and (Test-Path -LiteralPath $dawSettings)) {
    $wantDir = [IO.Path]::GetFullPath((Join-Path $mediaRoot 'MorningDAW_Projects')).TrimEnd('\')
    foreach ($pref in @(@{ File = 'pref_projects_dir.txt'; Label = 'Projects folder' }, @{ File = 'pref_export_dir.txt'; Label = 'Export folder' })) {
        $f = Join-Path $dawSettings $pref.File
        $val = if (Test-Path -LiteralPath $f) { (Get-Content -LiteralPath $f -Raw).Trim() } else { '' }
        $name = "MorningDAW $($pref.Label)"
        if ($val -and [IO.Path]::GetFullPath($val).TrimEnd('\') -ieq $wantDir) { Add-CheckResult $name 'PASS' $val }
        else {
            $now = if ($val) { $val } else { 'default (Documents\MorningDaw\Projects)' }
            Add-CheckResult $name 'WARN' "Is $now. Set Preferences > Behaviour > $($pref.Label) to $wantDir."
        }
    }
}

$null = Test-ConfigPath -Key 'ApplioRoot' -Optional -MissingHint 'Applio is only needed to train RVC voice models.'
$videoEngine = Test-ConfigPath -Key 'VideoEngineRoot' -MustContain 'scripts\lib\asr.mjs' -Optional -MissingHint 'Only needed for the Whisper lyric audit (Test-VocalLyrics.ps1).'
if ($videoEngine) {
    $nodeCmd = Get-Command node -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    $tjs = Test-Path -LiteralPath (Join-Path $videoEngine 'node_modules\@huggingface\transformers')
    if ($nodeCmd -and $tjs) { Add-CheckResult 'Whisper auditor' 'PASS' "node + transformers.js in VideoEngineRoot" }
    else { Add-CheckResult 'Whisper auditor' 'WARN' "$(if (-not $nodeCmd) { 'node not on PATH. ' })$(if (-not $tjs) { 'Run npm install in VideoEngineRoot.' })".Trim() }
}

# Stage 4 (optional): Symphonic Starter release packager + Faircamp static catalog
$isrcReg = if ($Config.PSObject.Properties['IsrcRegistrantCode']) { "$($Config.IsrcRegistrantCode)".Trim() } else { '' }
if ($isrcReg -and $isrcReg -match '^[A-Za-z0-9]{3}$') {
    Add-CheckResult 'ISRC registrant code' 'PASS' $isrcReg.ToUpperInvariant()
}
else {
    Add-CheckResult 'ISRC registrant code' 'WARN' 'Optional until Stage 4 release (register at usisrc.org and set IsrcRegistrantCode).'
}

$fcRaw = if ($Config.PSObject.Properties['FaircampExe']) { "$($Config.FaircampExe)" } else { '' }
$fcResolved = Resolve-StudioPath $fcRaw
$fcOnPath = Get-Command faircamp -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
if ($fcResolved -and (Test-Path -LiteralPath $fcResolved -PathType Leaf)) {
    Add-CheckResult 'Faircamp CLI' 'PASS' $fcResolved
}
elseif ($fcOnPath) {
    Add-CheckResult 'Faircamp CLI' 'PASS' $fcOnPath.Source
}
else {
    Add-CheckResult 'Faircamp CLI' 'WARN' 'Optional until Stage 4 site build (install Faircamp or set FaircampExe).'
}

# ---------------------------------------------------------------- tools on PATH
foreach ($tool in 'ffmpeg', 'git', 'claude') {
    $cmd = Get-Command $tool -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { Add-CheckResult $tool 'PASS' $cmd.Source }
    else { Add-CheckResult $tool 'FAIL' 'Not found on PATH' }
}

foreach ($tool in @(@{ Name = 'abcm2ps'; Key = 'AbcM2psExe' }, @{ Name = 'abc2midi'; Key = 'Abc2MidiExe' })) {
    $raw = if ($Config.PSObject.Properties[$tool.Key]) { "$($Config.($tool.Key))" } else { '' }
    $resolved = Resolve-StudioPath $raw
    $cmd = Get-Command $tool.Name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($resolved -and (Test-Path -LiteralPath $resolved -PathType Leaf)) { Add-CheckResult $tool.Name 'PASS' $resolved }
    elseif ($cmd) { Add-CheckResult $tool.Name 'PASS' $cmd.Source }
    else { Add-CheckResult $tool.Name 'WARN' "Optional: only Export-SongSheet.ps1 uses it (put it on PATH or set $($tool.Key))." }
}

$uv = Get-Command uv -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
if ($uv) { Add-CheckResult 'uv' 'PASS' $uv.Source }
else { Add-CheckResult 'uv' 'WARN' 'Not on PATH (optional)' }

# ---------------------------------------------------------------- GPU
$nvsmi = Get-Command nvidia-smi -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
if ($nvsmi) {
    # Collect all output before taking the first line: Select-Object -First would stop
    # the pipeline early and leave $LASTEXITCODE unset.
    $gpuLines = @(& $nvsmi.Source --query-gpu=name,driver_version,memory.total --format=csv,noheader 2>$null)
    $gpu = $gpuLines | Select-Object -First 1
    if ($LASTEXITCODE -eq 0 -and $gpu) { Add-CheckResult 'NVIDIA GPU' 'PASS' $gpu.Trim() }
    else { Add-CheckResult 'NVIDIA GPU' 'FAIL' 'nvidia-smi found but returned no GPU' }
}
else {
    Add-CheckResult 'NVIDIA GPU' 'FAIL' 'nvidia-smi not found on PATH'
}

# ---------------------------------------------------------------- ComfyUI Python + CUDA
if ($comfyPython) {
    $probe = 'import sys, torch; print(sys.version.split()[0], torch.__version__, torch.cuda.is_available())'
    $out = (& $comfyPython -c $probe 2>&1 | Out-String).Trim()
    if ($LASTEXITCODE -ne 0) {
        Add-CheckResult 'ComfyUI torch/CUDA' 'FAIL' "Python probe failed: $out"
    }
    else {
        $parts = $out -split '\s+'
        $detail = "Python $($parts[0]), torch $($parts[1]), CUDA $($parts[2])"
        if ($parts[2] -eq 'True') { Add-CheckResult 'ComfyUI torch/CUDA' 'PASS' $detail }
        else { Add-CheckResult 'ComfyUI torch/CUDA' 'FAIL' "$detail (CUDA unavailable)" }
    }
}

# ---------------------------------------------------------------- ComfyUI API
if ($SkipApi) {
    Add-CheckResult 'ComfyUI API' 'WARN' 'Skipped (-SkipApi)'
}
elseif ([string]::IsNullOrWhiteSpace($Config.ComfyUiUrl)) {
    Add-CheckResult 'ComfyUI API' 'FAIL' 'ComfyUiUrl is empty'
}
else {
    $url = $Config.ComfyUiUrl.TrimEnd('/')
    try {
        $stats = Invoke-RestMethod -Uri "$url/system_stats" -TimeoutSec 5
        $ver = $stats.system.comfyui_version
        Add-CheckResult 'ComfyUI API' 'PASS' ("$url (ComfyUI $ver)").Trim()
    }
    catch {
        Add-CheckResult 'ComfyUI API' 'WARN' "Not reachable at $url. Start ComfyUI to use the API scripts."
    }
}

# ---------------------------------------------------------------- git guardrails
Push-Location $RepoRoot
try {
    foreach ($probePath in 'studio.config.local.json', 'workspace/test.wav', 'workspace/voice.pth', 'workspace/video.mp4') {
        $null = & git check-ignore -q -- $probePath 2>$null
        if ($LASTEXITCODE -eq 0) { Add-CheckResult "gitignore: $probePath" 'PASS' 'Ignored' }
        else { Add-CheckResult "gitignore: $probePath" 'FAIL' 'NOT ignored. Fix .gitignore before adding media.' }
    }

    if ($mediaRoot -and $mediaRoot.StartsWith($RepoRoot, [System.StringComparison]::OrdinalIgnoreCase)) {
        $rel = $mediaRoot.Substring($RepoRoot.Length).TrimStart('\', '/').Replace('\', '/')
        if ($rel) {
            $null = & git check-ignore -q -- "$rel/" 2>$null
            if ($LASTEXITCODE -eq 0) { Add-CheckResult 'gitignore: MediaRoot' 'PASS' "$rel/ is ignored" }
            else { Add-CheckResult 'gitignore: MediaRoot' 'FAIL' "MediaRoot is inside the repo but $rel/ is not ignored" }
        }
    }

    $forbidden = '\.(wav|flac|mp3|ogg|aiff?|m4a|opus|mp4|pth|index|safetensors|ckpt|pt|bin|onnx|gguf)$|(^|/)studio\.config\.local\.json$'
    $tracked = @(& git ls-files 2>$null | Where-Object { $_ -match $forbidden })
    if ($tracked.Count -eq 0) { Add-CheckResult 'git: forbidden files tracked' 'PASS' 'None' }
    else { Add-CheckResult 'git: forbidden files tracked' 'FAIL' ($tracked -join ', ') }
}
finally {
    Pop-Location
}

# ---------------------------------------------------------------- report
$colors = @{ PASS = 'Green'; WARN = 'Yellow'; FAIL = 'Red' }
$width = ($script:Results.Check | Measure-Object -Maximum -Property Length).Maximum
Write-Host ''
foreach ($r in $script:Results) {
    Write-Host ('[{0}] ' -f $r.Status) -ForegroundColor $colors[$r.Status] -NoNewline
    Write-Host ("{0}  {1}" -f $r.Check.PadRight($width), $r.Detail)
}

$fails = @($script:Results | Where-Object Status -eq 'FAIL').Count
$warns = @($script:Results | Where-Object Status -eq 'WARN').Count
Write-Host ''
if ($fails -gt 0) {
    Write-Host "$fails check(s) failed, $warns warning(s)." -ForegroundColor Red
    exit 1
}
Write-Host "All required checks passed ($warns warning(s))." -ForegroundColor Green
exit 0
