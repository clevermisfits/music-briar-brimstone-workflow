#Requires -Version 5.1
<#
.SYNOPSIS
    Copies a trained RVC voice (.pth + .index) into the archive and into ComfyUI's RVC model folder.

.DESCRIPTION
    Renames both files to <ModelName>.pth and <ModelName>.index and copies them to:
      - <MediaRoot>\VoiceModels\<ModelName>\   (your archive)
      - <RvcModelsDir>\                         (the folder TTS-Audio-Suite scans)

    Matching names let TTS-Audio-Suite's "auto" index mode pair the index with the model.

    Safety checks before anything is copied:
      - refuses Applio's G_*.pth / D_*.pth training checkpoints (they are not voice models)
      - for every destination inside this git repo, 'git check-ignore' must confirm it is ignored
      - an existing destination with different contents is only replaced with -Force

    Copies are verified by SHA-256. Re-running with the same files does nothing.

.PARAMETER PthPath
    The inference .pth exported by Applio.

.PARAMETER IndexPath
    The matching .index file.

.PARAMETER ModelName
    Name for the voice: letters, digits, '-' and '_' only. It appears in ComfyUI as <ModelName>.pth.

.PARAMETER Force
    Replace existing files of the same name that have different contents.

.EXAMPLE
    pwsh -File Scripts/Deploy-VoiceModel.ps1 -PthPath <Applio>\logs\myvoice\myvoice_200e_4000s.pth -IndexPath <Applio>\logs\myvoice\myvoice.index -ModelName myvoice
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$PthPath,
    [Parameter(Mandatory)][string]$IndexPath,
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9][A-Za-z0-9_-]{0,63}$')][string]$ModelName,
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'StudioCommon.psm1') -Force

function Assert-SourceFile {
    param([string]$Path, [string]$Extension)
    $full = Resolve-StudioPath $Path
    if (-not $full -or -not (Test-Path -LiteralPath $full -PathType Leaf)) { throw "File not found: $Path" }
    $item = Get-Item -LiteralPath $full
    if ($item.Extension -ine $Extension) { throw "$($item.Name) is not a $Extension file." }
    if ($item.Length -eq 0) { throw "$($item.Name) is empty." }
    $item
}

function Assert-GitIgnored {
    # Throws if the path is inside the repo and git would not ignore it.
    param([string]$Path)
    $repo = Get-StudioRepoRoot
    $full = [System.IO.Path]::GetFullPath($Path)
    if (-not $full.StartsWith($repo.TrimEnd('\') + '\', [System.StringComparison]::OrdinalIgnoreCase)) {
        return 'outside repo'
    }
    $relative = $full.Substring($repo.TrimEnd('\').Length + 1).Replace('\', '/')
    $null = & git -C $repo check-ignore -q -- $relative 2>$null
    if ($LASTEXITCODE -ne 0) {
        throw "Refusing to copy: $relative is inside the repo and NOT ignored by .gitignore."
    }
    $null = & git -C $repo ls-files --error-unmatch -- $relative 2>$null
    if ($LASTEXITCODE -eq 0) {
        throw "Refusing to copy: $relative is already tracked by git. Remove it from the index first."
    }
    'ignored by git'
}

# ------------------------------------------------------------------ inputs
$pth = Assert-SourceFile $PthPath '.pth'
$index = Assert-SourceFile $IndexPath '.index'
if ($pth.Name -match '^[GD]_\d+\.pth$') {
    throw "$($pth.Name) is an Applio training checkpoint, not a voice model. Use the small inference .pth from logs\<name>\ (see Docs\APPLIO_8GB_RUNBOOK.md)."
}

$config = Get-StudioConfig
$mediaRoot = Resolve-StudioPath $config.MediaRoot
$rvcDir = Resolve-StudioPath (Get-StudioConfigValue $config 'RvcModelsDir')
if (-not $mediaRoot) { throw 'MediaRoot is not set in studio.config.local.json.' }
if (-not $rvcDir) { throw 'RvcModelsDir is not set in studio.config.local.json. Run Scripts\Install-ComfyAudioStack.ps1 first.' }

$archiveDir = Join-Path $mediaRoot "VoiceModels\$ModelName"
$copies = foreach ($dir in $archiveDir, $rvcDir) {
    [pscustomobject]@{ Source = $pth; Destination = Join-Path $dir "$ModelName.pth" }
    [pscustomobject]@{ Source = $index; Destination = Join-Path $dir "$ModelName.index" }
}

# ------------------------------------------------------------------ checks (nothing copied yet)
Write-Host "Voice model '$ModelName'"
Write-Host "  .pth   $($pth.FullName) ($([math]::Round($pth.Length / 1MB, 1)) MB)"
Write-Host "  .index $($index.FullName) ($([math]::Round($index.Length / 1MB, 1)) MB)"

foreach ($c in $copies) {
    $c | Add-Member -NotePropertyName GitStatus -NotePropertyValue (Assert-GitIgnored $c.Destination)
    $c | Add-Member -NotePropertyName SourceHash -NotePropertyValue (Get-FileHash -LiteralPath $c.Source.FullName -Algorithm SHA256).Hash
    $action = 'copy'
    if (Test-Path -LiteralPath $c.Destination) {
        $existing = (Get-FileHash -LiteralPath $c.Destination -Algorithm SHA256).Hash
        if ($existing -eq $c.SourceHash) { $action = 'unchanged' }
        elseif ($Force) { $action = 'replace' }
        else { throw "$($c.Destination) already exists with different contents. Use -Force to replace it, or choose another -ModelName." }
    }
    $c | Add-Member -NotePropertyName Action -NotePropertyValue $action
}

# ------------------------------------------------------------------ copy
foreach ($c in $copies) {
    if ($c.Action -eq 'unchanged') { continue }
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $c.Destination) | Out-Null
    Copy-Item -LiteralPath $c.Source.FullName -Destination $c.Destination -Force
    $copied = (Get-FileHash -LiteralPath $c.Destination -Algorithm SHA256).Hash
    if ($copied -ne $c.SourceHash) { throw "SHA-256 mismatch after copying to $($c.Destination)." }
}

Write-Host ''
foreach ($c in $copies) {
    Write-Host ("  {0,-9} {1,-14} {2}" -f $c.Action, $c.GitStatus, $c.Destination)
}
Write-Host ''
Write-Host "Deployed. In ComfyUI, refresh node definitions (press R) or restart; pick 'local:$ModelName.pth' in 'Load RVC Character Model' with index_mode 'auto'." -ForegroundColor Green
