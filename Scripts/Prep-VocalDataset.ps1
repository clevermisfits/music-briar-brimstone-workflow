#Requires -Version 5.1
<#
.SYNOPSIS
    Turns raw vocal takes into a clean RVC training set with ffmpeg. Originals are never modified.

.DESCRIPTION
    For every audio file in -SourceDir (top level only), writes a processed copy to -OutputDir:
      1. downmix to mono and resample to 40 kHz (soxr)
      2. 80 Hz high-pass (2-pole) to remove room rumble
      3. trim leading and trailing silence below -50 dB (50 ms of padding kept)
      4. peak-normalize to -1.0 dBFS (a single gain change; no compression or limiting)
      5. write 16-bit PCM WAV with triangular dither

    Steps 1-3 are rendered to a 32-bit float temp file so measuring the peak and applying the gain
    never clips. -HoldoutClip goes through the same chain but is written to
    <MediaRoot>\RawVocals\test_clip.wav instead of the training set, for auditioning checkpoints.

.PARAMETER SourceDir
    Folder with the raw takes (.wav .flac .aif .aiff .m4a .mp3 .ogg .opus). Read only.

.PARAMETER OutputDir
    Folder for the cleaned training set. Default: <MediaRoot>\RawVocals\Cleaned.

.PARAMETER HoldoutClip
    File name (in SourceDir) or full path of one take to exclude from training and save as test_clip.wav.

.PARAMETER HoldoutOutput
    Where the processed holdout clip is written. Default: <MediaRoot>\RawVocals\test_clip.wav.

.EXAMPLE
    pwsh -File Scripts/Prep-VocalDataset.ps1 -SourceDir workspace\RawVocals\Takes -HoldoutClip verse2.wav
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$SourceDir,
    [string]$OutputDir,
    [string]$HoldoutClip,
    [string]$HoldoutOutput
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'StudioCommon.psm1') -Force

$SampleRate = 40000
$HighPassHz = 80
$SilenceDb = -50
$TargetPeakDb = -1.0
$AudioExtensions = '.wav', '.flac', '.aif', '.aiff', '.m4a', '.mp3', '.ogg', '.opus'

function Invoke-Ffmpeg {
    # Runs ffmpeg quietly; returns stderr lines (where ffmpeg prints filter reports). Throws on failure.
    param([string[]]$ArgumentList)
    $output = & ffmpeg -hide_banner -nostdin @ArgumentList 2>&1 | ForEach-Object { "$_" }
    if ($LASTEXITCODE -ne 0) {
        throw "ffmpeg failed (exit $LASTEXITCODE):`n" + (($output | Select-Object -Last 15) -join "`n")
    }
    $output
}

function Get-PeakDb {
    # Sample peak in dBFS via volumedetect, or $null for digital silence.
    param([string]$Path)
    $report = Invoke-Ffmpeg @('-i', $Path, '-af', 'volumedetect', '-f', 'null', '-')
    $pattern = 'max_volume:\s*(-?[\d.]+|-inf) dB'
    $line = $report | Where-Object { $_ -match $pattern } | Select-Object -Last 1
    if (-not $line -or $line -notmatch $pattern -or $Matches[1] -eq '-inf') { return $null }
    [double]::Parse($Matches[1], [System.Globalization.CultureInfo]::InvariantCulture)
}

function Get-DurationSeconds {
    param([string]$Path)
    $value = (& ffprobe -v error -show_entries format=duration -of csv=p=0 $Path | Out-String).Trim()
    if ($LASTEXITCODE -ne 0 -or -not $value) { throw "ffprobe could not read $Path" }
    [double]::Parse($value, [System.Globalization.CultureInfo]::InvariantCulture)
}

function Convert-VocalTake {
    # Runs the full chain on one file. Returns a result object, or $null if the take is silent.
    param([string]$InputPath, [string]$OutputPath, [string]$TempDir)
    $temp = Join-Path $TempDir ([System.IO.Path]::GetRandomFileName() + '.wav')
    $trim = "silenceremove=start_periods=1:start_threshold=${SilenceDb}dB:start_silence=0.05"
    $chain = "aformat=channel_layouts=mono,aresample=${SampleRate}:resampler=soxr:precision=28," +
             "highpass=f=${HighPassHz}:poles=2,$trim,areverse,$trim,areverse"
    $null = Invoke-Ffmpeg @('-y', '-i', $InputPath, '-map', '0:a:0', '-af', $chain, '-c:a', 'pcm_f32le', $temp)

    $peak = Get-PeakDb $temp
    if ($null -eq $peak) {
        Remove-Item -LiteralPath $temp -Force
        return $null
    }
    $gain = [math]::Round($TargetPeakDb - $peak, 2)
    $gainText = $gain.ToString('0.00', [System.Globalization.CultureInfo]::InvariantCulture)
    $final = "volume=${gainText}dB,aresample=out_sample_fmt=s16:dither_method=triangular"
    $null = Invoke-Ffmpeg @('-y', '-i', $temp, '-af', $final, '-c:a', 'pcm_s16le', '-ar', "$SampleRate", '-ac', '1', $OutputPath)
    Remove-Item -LiteralPath $temp -Force

    [pscustomobject]@{
        File        = Split-Path -Leaf $OutputPath
        Seconds     = [math]::Round((Get-DurationSeconds $OutputPath), 1)
        PeakBeforeDb = $peak
        GainDb      = $gain
    }
}

# ------------------------------------------------------------------ setup
foreach ($tool in 'ffmpeg', 'ffprobe') {
    if (-not (Get-Command $tool -CommandType Application -ErrorAction SilentlyContinue)) { throw "$tool is not on PATH." }
}
$config = Get-StudioConfig
$mediaRoot = Resolve-StudioPath $config.MediaRoot
$rawVocals = Join-Path $mediaRoot 'RawVocals'
$testClipPath = if ($HoldoutOutput) { [System.IO.Path]::GetFullPath((Resolve-StudioPath $HoldoutOutput)) } else { Join-Path $rawVocals 'test_clip.wav' }

$SourceDir = (Resolve-Path -LiteralPath (Resolve-StudioPath $SourceDir)).Path
if (-not $OutputDir) { $OutputDir = Join-Path $rawVocals 'Cleaned' }
$OutputDir = [System.IO.Path]::GetFullPath((Resolve-StudioPath $OutputDir))
if ($OutputDir.TrimEnd('\') -ieq $SourceDir.TrimEnd('\')) {
    throw 'OutputDir must differ from SourceDir; originals are never overwritten.'
}

$sources = @(Get-ChildItem -LiteralPath $SourceDir -File |
    Where-Object { $AudioExtensions -contains $_.Extension.ToLowerInvariant() -and $_.FullName -ine $testClipPath } |
    Sort-Object Name)
if ($sources.Count -eq 0) { throw "No audio files ($($AudioExtensions -join ' ')) in $SourceDir." }

$holdout = $null
if ($HoldoutClip) {
    $candidate = if ([System.IO.Path]::IsPathRooted($HoldoutClip)) { $HoldoutClip } else { Join-Path $SourceDir $HoldoutClip }
    $holdout = $sources | Where-Object { $_.FullName -ieq [System.IO.Path]::GetFullPath($candidate) } | Select-Object -First 1
    if (-not $holdout) { throw "HoldoutClip '$HoldoutClip' is not one of the audio files in $SourceDir." }
}
$training = @($sources | Where-Object { -not $holdout -or $_.FullName -ine $holdout.FullName })

$dupes = $training | Group-Object { $_.BaseName.ToLowerInvariant() } | Where-Object Count -gt 1
if ($dupes) {
    throw ('These takes would overwrite each other as .wav (same name, different extension): ' +
        (($dupes | ForEach-Object { $_.Group.Name -join ' / ' }) -join '; '))
}

New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
$expected = @($training | ForEach-Object { "$($_.BaseName).wav" })
$stale = @(Get-ChildItem -LiteralPath $OutputDir -Filter *.wav -File | Where-Object { $expected -notcontains $_.Name })

$tempDir = Join-Path ([System.IO.Path]::GetTempPath()) "studio-vocalprep-$PID"
New-Item -ItemType Directory -Force -Path $tempDir | Out-Null

# ------------------------------------------------------------------ process
$results = [System.Collections.Generic.List[object]]::new()
$warnings = [System.Collections.Generic.List[string]]::new()
try {
    Write-Host "Source: $SourceDir (read only)"
    Write-Host "Output: $OutputDir"
    foreach ($take in $training) {
        Write-Host "  $($take.Name)"
        $r = Convert-VocalTake -InputPath $take.FullName -OutputPath (Join-Path $OutputDir "$($take.BaseName).wav") -TempDir $tempDir
        if (-not $r) { $warnings.Add("$($take.Name) is silent after trimming; skipped."); continue }
        if ($r.PeakBeforeDb -ge -0.1) { $warnings.Add("$($take.Name) peaks at $($r.PeakBeforeDb) dBFS and may be clipped; consider re-recording it.") }
        if ($r.Seconds -lt 1) { $warnings.Add("$($take.Name) is under 1 s after trimming.") }
        $results.Add($r)
    }

    if ($holdout) {
        Write-Host "  $($holdout.Name)  ->  $testClipPath (holdout, not in training set)"
        $h = Convert-VocalTake -InputPath $holdout.FullName -OutputPath $testClipPath -TempDir $tempDir
        if (-not $h) { $warnings.Add("Holdout $($holdout.Name) is silent after trimming; test_clip.wav not written.") }
    }
}
finally {
    Remove-Item -LiteralPath $tempDir -Recurse -Force -ErrorAction SilentlyContinue
}

# ------------------------------------------------------------------ report
Write-Host ''
$results | Format-Table File, Seconds, @{ n = 'Peak in (dBFS)'; e = { $_.PeakBeforeDb } }, @{ n = 'Gain (dB)'; e = { $_.GainDb } } -AutoSize | Out-String | Write-Host
foreach ($s in $stale) { $warnings.Add("$($s.Name) in OutputDir was not produced by this run and will still be picked up by training. Remove it if it is out of date.") }

$totalMinutes = [math]::Round((($results | Measure-Object Seconds -Sum).Sum) / 60, 2)
if ($totalMinutes -lt 10) { $warnings.Add("Only $totalMinutes min of clean vocals. RVC models usually improve with 10-30 min.") }
foreach ($w in $warnings) { Write-Host "WARNING: $w" -ForegroundColor Yellow }

Write-Host ("Clean vocal duration: {0} min across {1} file(s) (40 kHz, 16-bit, mono)." -f $totalMinutes, $results.Count) -ForegroundColor Green
if ($holdout -and (Test-Path -LiteralPath $testClipPath)) { Write-Host "Holdout clip: $testClipPath" }
