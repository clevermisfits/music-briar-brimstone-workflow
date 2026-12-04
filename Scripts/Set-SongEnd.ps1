#Requires -Version 7.0
<#
.SYNOPSIS
    Ends a song shortly after its last sung line: trims every stem (and a draft preview) to the same
    length, with a fade-out, so a long instrumental tail does not drag on after the lyrics.

.DESCRIPTION
    ACE-Step drafts run for the full -Duration even when the lyrics finish early, which can leave
    30-60 s of band vamping after the last line. This script finds where the lead vocal stem goes
    silent for good (ffmpeg silencedetect), rounds up to the next bar line, adds -TailBars bars of
    ring-out, and fades out over the last -FadeBars bars.

    Works on an export folder made by Export-SongStems.ps1. The untouched stems are moved to an
    untrimmed\ subfolder the first time; later runs always trim from those originals, so the script
    can be re-run with different settings. Every stem in track_meta.json is cut to the same length,
    so they stay sample-aligned. The source draft is also trimmed to 00_draft_trimmed.wav (at its own
    sample rate) for listening. track_meta.json gets the new durations and a "trim" record.

    All output stays 32-bit float WAV.

    YuE2 takes (New-SongDraft.ps1 drafts) are left alone unless -EndSec is
    given: YuE2 stops where the score ends, so the outro after the last line is written, not a vamp.
    Trimming is for ACE-Step takes (New-SongDraftAceStep.ps1), which fill their whole -Duration.

.PARAMETER ExportDir
    Export folder containing track_meta.json. Default: the newest such folder in ComfyExportsDir.

.PARAMETER TailBars
    Whole bars to keep after the bar in which the vocal ends (default 2).

.PARAMETER FadeBars
    Length of the fade-out, in bars, ending at the cut (default 1).

.PARAMETER EndSec
    Cut at this time (seconds) instead of detecting the vocal end. The fade still applies.

.PARAMETER SilenceDb
    Level below which the vocal stem counts as silent (default -38 dB).

.EXAMPLE
    pwsh -File Scripts/Set-SongEnd.ps1 -ExportDir workspace\ComfyExports\2026-12-02-every-saint-has-a-shovel

.EXAMPLE
    pwsh -File Scripts/Set-SongEnd.ps1 -TailBars 4 -FadeBars 2 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$ExportDir,
    [ValidateRange(0, 32)][int]$TailBars = 2,
    [ValidateRange(0, 16)][double]$FadeBars = 1,
    [ValidateRange(1, 1000)][double]$EndSec,
    [ValidateRange(-90, -10)][double]$SilenceDb = -38
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'StudioCommon.psm1') -Force

$config = Get-StudioConfig

# ------------------------------------------------------------------ find the export
if (-not $ExportDir) {
    $exportsRoot = Resolve-StudioPath $config.ComfyExportsDir
    $latest = Get-ChildItem -LiteralPath $exportsRoot -Directory |
        Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'track_meta.json') } |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $latest) { throw "No export with a track_meta.json in $exportsRoot. Run Scripts/Export-SongStems.ps1 first." }
    $ExportDir = $latest.FullName
}
$ExportDir = (Resolve-Path -LiteralPath (Resolve-StudioPath $ExportDir)).Path
$metaPath = Join-Path $ExportDir 'track_meta.json'
if (-not (Test-Path -LiteralPath $metaPath)) { throw "No track_meta.json in $ExportDir." }
$meta = Get-Content -LiteralPath $metaPath -Raw | ConvertFrom-Json -AsHashtable -Depth 20
if (-not $meta.stems -or $meta.stems.Count -eq 0) { throw "track_meta.json lists no stems." }

$untrimmedDir = Join-Path $ExportDir 'untrimmed'
function Get-SourcePath([string]$File) {
    # Originals live in untrimmed\ once the song has been trimmed; until then, in the export folder.
    $orig = Join-Path $untrimmedDir $File
    if (Test-Path -LiteralPath $orig) { return $orig }
    return (Join-Path $ExportDir $File)
}

# The draft's own metadata: its lyric and preset (for the singing-rate calibration) and its kind.
$draftMeta = $null
$draftMetaPath = if ($meta.source_wav) { Join-Path (Split-Path -Parent $meta.source_wav) 'draft_meta.json' }
if ($draftMetaPath -and (Test-Path -LiteralPath $draftMetaPath)) {
    $draftMeta = Get-Content -LiteralPath $draftMetaPath -Raw | ConvertFrom-Json -AsHashtable -Depth 20
}
# A YuE2 take (Graph A draft) ends where its score ends, outro included, so there
# is no vamp to cut, and its singing rate says nothing about an ACE-Step preset.
$isYue2 = $draftMeta -and ($draftMeta.kind -eq 'cover' -or "$($draftMeta.generator.model)" -match 'YuE2')
if ($isYue2 -and -not $PSBoundParameters.ContainsKey('EndSec')) {
    Write-Host 'This export is a YuE2 take: YuE2 ends where the score ends, so there is no tail to trim. Pass -EndSec to cut it anyway.' -ForegroundColor Yellow
    return
}

# ------------------------------------------------------------------ bar length
if (-not $meta.bpm) { throw 'track_meta.json has no bpm; cannot work out bar lengths.' }
$beatsPerBar = 4
if ("$($meta.time_signature)" -match '^\s*(\d+)') { $beatsPerBar = [int]$Matches[1] }
$barSec = 60.0 / [double]$meta.bpm * $beatsPerBar

# ------------------------------------------------------------------ where the vocal ends
$leadStem = @('01_vocals_rvc', '02_vocals_orig') | Where-Object { $meta.stems.Contains($_) } | Select-Object -First 1
if (-not $leadStem) { throw 'No vocal stem (01_vocals_rvc or 02_vocals_orig) in track_meta.json.' }
$leadPath = Get-SourcePath $meta.stems[$leadStem].file
$duration = (Get-AudioStreamInfo $leadPath).Duration

$vocalEnd = $null
if (-not $PSBoundParameters.ContainsKey('EndSec')) {
    $log = & ffmpeg -hide_banner -nostats -i $leadPath -af "silencedetect=noise=${SilenceDb}dB:d=1.5" -f null - 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) { throw "ffmpeg silencedetect failed on $leadPath" }
    $starts = [regex]::Matches($log, 'silence_start: ([\d.]+)') | ForEach-Object { [double]$_.Groups[1].Value }
    $ends = [regex]::Matches($log, 'silence_end: ([\d.]+)') | ForEach-Object { [double]$_.Groups[1].Value }
    $vocalEnd = $duration
    if ($starts) {
        $lastStart = @($starts)[-1]
        # The last silence runs to the end of the file when it has no end, or its end is the file's end.
        $lastEnd = if (@($ends).Count -ge @($starts).Count) { @($ends)[-1] } else { $duration }
        if ($lastEnd -ge $duration - 0.25) { $vocalEnd = $lastStart }
    }
    $EndSec = [math]::Ceiling($vocalEnd / $barSec) * $barSec + $TailBars * $barSec
}
$EndSec = [math]::Round([math]::Min($EndSec, $duration), 3)
$fadeSec = [math]::Round([math]::Min($FadeBars * $barSec, $EndSec), 3)

if ($null -ne $vocalEnd) {
    Write-Host ("Lead vocal ({0}) ends at {1:N1} s of {2:N1} s." -f $leadStem, $vocalEnd, $duration)
}

# ------------------------------------------------------------------ singing-rate calibration
# New-SongDraftAceStep.ps1 sizes durations as syllables / syllables_per_sec; measure the real rate here so
# the preset's value can be tuned. The draft's lyric and preset come from its draft_meta.json.
$calibration = $null
if ($null -ne $vocalEnd -and $vocalEnd -lt $duration -and $draftMeta -and -not $isYue2) {
    if ($draftMeta.lyrics) {
        $syll = (Get-LyricStats $draftMeta.lyrics).Syllables
        $rate = [math]::Round($syll / $vocalEnd, 2)
        $calibration = [ordered]@{
            preset = $draftMeta.preset; lyric_syllables = $syll; vocal_end_sec = [math]::Round($vocalEnd, 3)
            measured_syllables_per_sec = $rate; drafted_syllables_per_sec = $draftMeta.syllables_per_sec
            drafted_duration_sec = $draftMeta.duration_sec
        }
        $planned = if ($draftMeta.syllables_per_sec) { " (the draft assumed $($draftMeta.syllables_per_sec))" } else { '' }
        Write-Host ("Singing rate: {0} syllables by {1:N1} s = {2} syll/s{3}. Tune syllables_per_sec for preset '{4}' in Styles/acestep_presets.json if this holds across songs." -f $syll, $vocalEnd, $rate, $planned, $draftMeta.preset)
    }
}
if ($EndSec -ge $duration - 0.5) {
    Write-Host 'The song already ends within half a second of that point; nothing to trim.' -ForegroundColor Yellow
    return
}
Write-Host ("Cutting at {0:N2} s ({1:N1} bars of {2:N2} s), fade-out {3:N2} s; removes {4:N1} s." -f $EndSec, ($EndSec / $barSec), $barSec, $fadeSec, ($duration - $EndSec))

if (-not $PSCmdlet.ShouldProcess($ExportDir, "Trim stems to $EndSec s")) { return }

# ------------------------------------------------------------------ trim
function Invoke-Trim([string]$Source, [string]$Dest) {
    $rate = (Get-AudioStreamInfo $Source).SampleRate
    $fadeStart = [math]::Max(0, $EndSec - $fadeSec)
    $filter = if ($fadeSec -gt 0) { "afade=t=out:st=${fadeStart}:d=${fadeSec}" } else { 'anull' }
    $tmp = "$Dest.tmp.wav"
    & ffmpeg -hide_banner -loglevel error -y -i $Source -t $EndSec -af $filter -c:a pcm_f32le -ar $rate $tmp
    if ($LASTEXITCODE -ne 0) { Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue; throw "ffmpeg could not trim $Source" }
    Move-Item -LiteralPath $tmp -Destination $Dest -Force
    Get-AudioStreamInfo $Dest
}

New-Item -ItemType Directory -Force -Path $untrimmedDir | Out-Null
foreach ($name in @($meta.stems.Keys)) {
    $file = $meta.stems[$name].file
    $inFolder = Join-Path $ExportDir $file
    $orig = Join-Path $untrimmedDir $file
    if (-not (Test-Path -LiteralPath $orig)) {
        if (-not (Test-Path -LiteralPath $inFolder)) { throw "Stem file missing: $inFolder" }
        Move-Item -LiteralPath $inFolder -Destination $orig
    }
    $info = Invoke-Trim $orig $inFolder
    $meta.stems[$name].duration_sec = $info.Duration
    Write-Host ("  {0,-16} {1} Hz, {2} ch, {3} s" -f $file, $info.SampleRate, $info.Channels, $info.Duration)
}

$preview = $null
if ($meta.source_wav -and (Test-Path -LiteralPath $meta.source_wav)) {
    $preview = '00_draft_trimmed.wav'
    $info = Invoke-Trim $meta.source_wav (Join-Path $ExportDir $preview)
    Write-Host ("  {0,-16} {1} Hz, {2} ch, {3} s (full mix, for listening)" -f $preview, $info.SampleRate, $info.Channels, $info.Duration)
}

$meta['trim'] = [ordered]@{
    trimmed         = (Get-Date).ToString('o')
    lead_stem       = $leadStem
    vocal_end_sec   = if ($null -ne $vocalEnd) { [math]::Round($vocalEnd, 3) } else { $null }
    end_sec         = $EndSec
    fade_sec        = $fadeSec
    tail_bars       = if ($null -ne $vocalEnd) { $TailBars } else { $null }
    untrimmed_sec   = $duration
    untrimmed_dir   = 'untrimmed'
    draft_preview   = $preview
    calibration     = $calibration
}
[System.IO.File]::WriteAllText($metaPath, ($meta | ConvertTo-Json -Depth 10) + "`n", [System.Text.UTF8Encoding]::new($false))

Write-Host ''
Write-Host "Trimmed: $ExportDir (originals in untrimmed\)" -ForegroundColor Green
