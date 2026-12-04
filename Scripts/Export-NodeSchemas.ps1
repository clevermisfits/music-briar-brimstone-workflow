#Requires -Version 7.0
<#
.SYNOPSIS
    Saves the input/output schemas of the pipeline's ComfyUI nodes to Workflows\node_schemas.json.

.DESCRIPTION
    Queries <ComfyUiUrl>/object_info and keeps the nodes the workflows are built from:
      - ACE-Step nodes (class name contains "AceStep") and the core loader, sampler and audio nodes
      - every node from ComfyUI-MelBandRoFormer and audio-separation-nodes-comfyui
      - TTS-Audio-Suite's RVC Engine, Voice Changer, Load RVC Character Model and RVC pitch options
      - ComfyUI-HQ-Audio's HighQualityAudioSaver (32-bit float WAV export) and AudioAdjustVolume
      - ComfyUI's native YuE2 nodes (Graph A)

    Dropdown lists that contain local file names (models, audio, anything with a path or file
    extension) are emptied and marked "local_files_stripped": true, so the tracked file has no
    machine-specific content. The script refuses to write if a drive-letter path or the
    Windows user name is still present.

    Exits 1 if a required node is missing from the server.

.PARAMETER Url
    ComfyUI base URL. Defaults to ComfyUiUrl from studio.config.local.json.

.PARAMETER OutFile
    Output path. Defaults to Workflows\node_schemas.json.

.EXAMPLE
    pwsh -File Scripts/Export-NodeSchemas.ps1 -Url http://127.0.0.1:8189
#>
[CmdletBinding()]
param(
    [string]$Url,
    [string]$OutFile
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'StudioCommon.psm1') -Force

$config = Get-StudioConfig
if (-not $Url) { $Url = $config.ComfyUiUrl }
$Url = $Url.TrimEnd('/')
if (-not $OutFile) { $OutFile = Join-Path (Get-StudioRepoRoot) 'Workflows\node_schemas.json' }

# Nodes always exported by class name.
$classNames = @(
    'CheckpointLoaderSimple', 'ModelSamplingAuraFlow', 'ConditioningZeroOut', 'KSampler', 'LoadAudio', 'SaveAudio', 'SaveAudioAdvanced', 'PreviewAudio',
    'VAEDecodeAudio', 'VAEDecodeAudioTiled', 'VAEEncodeAudio',
    'RVCEngineNode', 'UnifiedVoiceChangerNode', 'LoadRVCModelNode', 'RVCPitchOptionsNode',
    'HighQualityAudioSaver', 'AudioAdjustVolume',
    'YuE2GenerateMusic', 'YuE2GenerateABC', 'EmptyYuE2LatentAudio', 'PreviewAny'
)
$classPattern = '(?i)acestep'
# Node packs exported in full (matched against the end of python_module).
$packModules = @('ComfyUI-MelBandRoFormer', 'audio-separation-nodes-comfyui')

# Each required group must match at least one exported node, or the export fails.
$required = [ordered]@{
    'ACE-Step 1.5 text encoder'  = { param($n) $n.Contains('TextEncodeAceStepAudio1.5') }
    'MelBandRoFormer pack'       = { param($n, $m) @($m.Values | Where-Object { $_ -like '*ComfyUI-MelBandRoFormer' }).Count -gt 0 }
    'AudioSeparation'            = { param($n) $n.Contains('AudioSeparation') }
    'RVC Engine'                 = { param($n) $n.Contains('RVCEngineNode') }
    'Voice Changer'              = { param($n) $n.Contains('UnifiedVoiceChangerNode') }
    'Load RVC Character Model'   = { param($n) $n.Contains('LoadRVCModelNode') }
    'LoadAudio'                  = { param($n) $n.Contains('LoadAudio') }
    'SaveAudio'                  = { param($n) $n.Contains('SaveAudio') }
    'HighQualityAudioSaver (WAV)' = { param($n) $n.Contains('HighQualityAudioSaver') }
    'YuE2 (Graph A)'             = { param($n) $n.Contains('YuE2GenerateABC') -and $n.Contains('YuE2GenerateMusic') -and $n.Contains('EmptyYuE2LatentAudio') }
}

$fileLike = '(?i)([\\/]|\.(pth|index|safetensors|sft|ckpt|pt|bin|onnx|gguf|wav|flac|mp3|ogg|m4a|aiff?|opus|json|ya?ml|txt|png|jpe?g|webp|mp4|webm|npy|npz)$)'

function Remove-LocalFileOptions {
    # Empties file-name entries from one input spec (legacy [list, opts] or ["COMBO", {options}]), in place.
    param([object[]]$Spec)
    if (-not $Spec -or $Spec.Count -eq 0) { return }
    $opts = if ($Spec.Count -gt 1 -and $Spec[1] -is [System.Collections.IDictionary]) { $Spec[1] } else { $null }

    $values = $null
    $legacy = $Spec[0] -is [System.Collections.IList] -and $Spec[0] -isnot [string]
    if ($legacy) { $values = @($Spec[0]) }
    elseif ($Spec[0] -eq 'COMBO' -and $opts -and $opts.Contains('options')) { $values = @($opts['options']) }
    if ($null -eq $values) { return }

    $stripped = @($values | Where-Object { "$_" -match $fileLike })
    if ($stripped.Count -eq 0) { return }
    $kept = [object[]]@($values | Where-Object { "$_" -notmatch $fileLike })

    if ($legacy) { $Spec[0] = $kept } else { $opts['options'] = $kept }
    if ($opts) {
        if ($opts.Contains('default') -and "$($opts['default'])" -match $fileLike) { $opts.Remove('default') }
        $opts['local_files_stripped'] = $true
    }
    elseif ($Spec.Count -eq 1) {
        # No options dict to annotate; nothing else to do.
    }
}

Write-Host "Querying $Url/object_info ..."
$raw = (Invoke-WebRequest -Uri "$Url/object_info" -TimeoutSec 180).Content
$all = $raw | ConvertFrom-Json -AsHashtable -Depth 100
$stats = Invoke-RestMethod -Uri "$Url/system_stats" -TimeoutSec 30

$selected = [ordered]@{}
foreach ($name in ($all.Keys | Sort-Object)) {
    $node = $all[$name]
    $module = "$($node['python_module'])"
    $packMatch = $packModules | Where-Object { $module -like "*$_" }
    if ($classNames -contains $name -or $name -match $classPattern -or $packMatch) {
        $selected[$name] = $node
    }
}

$modules = @{}
foreach ($name in $selected.Keys) { $modules[$name] = "$($selected[$name]['python_module'])" }
$missing = @($required.Keys | Where-Object { -not (& $required[$_] $selected $modules) })
if ($missing.Count -gt 0) {
    Write-Host ('Missing required nodes: ' + ($missing -join ', ')) -ForegroundColor Red
    Write-Host 'Restart ComfyUI after installing node packs, and check the log for import errors.'
    exit 1
}

foreach ($name in $selected.Keys) {
    $inputs = $selected[$name]['input']
    if (-not $inputs) { continue }
    foreach ($section in 'required', 'optional') {
        if (-not $inputs.Contains($section)) { continue }
        foreach ($inputName in @($inputs[$section].Keys)) {
            $spec = $inputs[$section][$inputName]
            if ($spec -is [System.Collections.IList]) { Remove-LocalFileOptions -Spec ([object[]]$spec) ; $inputs[$section][$inputName] = $spec }
        }
    }
}

$doc = [ordered]@{
    _meta = [ordered]@{
        generated_utc   = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
        source          = 'ComfyUI /object_info'
        comfyui_version = $stats.system.comfyui_version
        python_version  = ($stats.system.python_version -split '\s')[0]
        pytorch_version = $stats.system.pytorch_version
        node_count      = $selected.Count
        note            = 'Dropdowns listing local files were emptied (local_files_stripped). Regenerate with Scripts/Export-NodeSchemas.ps1.'
    }
    nodes = $selected
}
$json = $doc | ConvertTo-Json -Depth 100

if ($json -match '[A-Za-z]:\\\\' -or ($env:USERNAME -and $json -match [regex]::Escape($env:USERNAME))) {
    Write-Host 'Refusing to write: the output still contains a local path or the Windows user name.' -ForegroundColor Red
    ($json -split "`n") | Where-Object { $_ -match '[A-Za-z]:\\\\' -or ($env:USERNAME -and $_ -match [regex]::Escape($env:USERNAME)) } |
        Select-Object -First 10 | ForEach-Object { Write-Host "  $($_.Trim())" }
    exit 1
}

New-Item -ItemType Directory -Force -Path (Split-Path -Parent $OutFile) | Out-Null
[System.IO.File]::WriteAllText($OutFile, $json + "`n", [System.Text.UTF8Encoding]::new($false))
Write-Host ("Wrote {0} nodes to {1}" -f $selected.Count, $OutFile) -ForegroundColor Green
$selected.Keys | ForEach-Object { Write-Host "  $_  ($($selected[$_]['display_name']))" }
