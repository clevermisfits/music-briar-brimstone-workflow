#Requires -Version 7.0
<#
.SYNOPSIS
    Gets a song's stems ready for MorningDAW: prints a checklist, opens the stem folder, and copies the
    filled-in DAW prompt to the clipboard.

.DESCRIPTION
    Reads track_meta.json from an export folder made by Export-SongStems.ps1, fills in the matching
    template from DawPrompts\ (BPM, key, scale, time signature, stems, lead vocal, voice notes), and
    copies it to the clipboard with Set-Clipboard. The filled-in prompt carries every value it needs,
    so it works in Claude Code with the morningdaw MCP server or in MorningDAW's Assistant (Ctrl+I).

    Step 1 copies DawPrompts\01_init_session.md (project settings, tracks, import).
    Step 2 copies DawPrompts\02_hybrid_mix_chain.md (mix chain), after the MIDI conversions. It also
    measures each stem's peak with ffmpeg (the DAW tools cannot) to set the input trims, and passes on
    the draft's style text so the mix can keep acoustic instruments in front.

.PARAMETER ExportDir
    Export folder containing track_meta.json. Default: the newest such folder in ComfyExportsDir.

.PARAMETER Step
    1 (default) or 2: which prompt to copy.

.PARAMETER NoExplorer
    Do not open the folder in Explorer.

.EXAMPLE
    pwsh -File Scripts/Open-SongInDaw.ps1

.EXAMPLE
    pwsh -File Scripts/Open-SongInDaw.ps1 -Step 2
#>
[CmdletBinding()]
param(
    [string]$ExportDir,
    [ValidateSet(1, 2)][int]$Step = 1,
    [switch]$NoExplorer
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'StudioCommon.psm1') -Force

$StemRoles = [ordered]@{
    '01_vocals_rvc'  = @{ Group = 'Vocals'; Role = 'lead vocal converted with RVC' }
    '02_vocals_orig' = @{ Group = 'Vocals'; Role = 'original vocal from the draft' }
    '03_drums'       = @{ Group = 'Rhythm'; Role = 'drums' }
    '04_bass'        = @{ Group = 'Rhythm'; Role = 'bass' }
    '05_other'       = @{ Group = 'Music';  Role = 'other instruments' }
}

$repo = Get-StudioRepoRoot
$config = Get-StudioConfig
$exportsRoot = Resolve-StudioPath $config.ComfyExportsDir

# ------------------------------------------------------------------ find the export
if (-not $ExportDir) {
    $latest = Get-ChildItem -LiteralPath $exportsRoot -Directory |
        Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'track_meta.json') } |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $latest) { throw "No export with a track_meta.json in $exportsRoot. Run Scripts/Export-SongStems.ps1 first." }
    $ExportDir = $latest.FullName
}
$ExportDir = (Resolve-Path -LiteralPath (Resolve-StudioPath $ExportDir)).Path
$metaPath = Join-Path $ExportDir 'track_meta.json'
if (-not (Test-Path -LiteralPath $metaPath)) { throw "No track_meta.json in $ExportDir." }
$meta = Get-Content -LiteralPath $metaPath -Raw | ConvertFrom-Json

# ------------------------------------------------------------------ values
$bpm = if ($meta.bpm) { "$($meta.bpm)" } else { 'unknown' }
$keyRoot = 'unknown'; $scale = 'unknown'
if ($meta.key -and $meta.key -match '^\s*(\S+)\s+(major|minor)\s*$') { $keyRoot = $Matches[1]; $scale = $Matches[2] }
$timeSig = if ($meta.time_signature) { "$($meta.time_signature)" } else { 'unknown' }
$sampleRate = if ($meta.sample_rate) { "$($meta.sample_rate)" } else { '44100' }

$stems = [ordered]@{}
foreach ($name in $StemRoles.Keys) {
    $s = $meta.stems.$name
    if ($s -and (Test-Path -LiteralPath (Join-Path $ExportDir $s.file))) { $stems[$name] = $s }
}
if ($stems.Count -eq 0) { throw "track_meta.json lists no stems that exist in $ExportDir." }

$rvcSkipped = [bool]$meta.rvc.skipped -or -not $stems.Contains('01_vocals_rvc')
$leadVocal = if ($rvcSkipped) { '02_vocals_orig' } else { '01_vocals_rvc' }
$voiceModel = if (-not $rvcSkipped) { "$($meta.rvc.voice_model)" } else { '' }
# A voice is the artist's own only if Deploy-VoiceModel.ps1 put it in RvcModelsDir. 'local:' alone is not
# enough: a downloaded catalogue voice (e.g. local:Claire.pth) is local too.
$rvcDir = Resolve-StudioPath (Get-StudioConfigValue $config 'RvcModelsDir')
$deployedFlag = $meta.rvc.PSObject.Properties['voice_model_deployed']
$voiceDeployed = if ($deployedFlag) { [bool]$deployedFlag.Value }
                 else { [bool]($rvcDir -and $voiceModel -like 'local:*' -and (Test-Path -LiteralPath (Join-Path $rvcDir ($voiceModel -replace '^local:', '')))) }
$placeholderVoice = -not $rvcSkipped -and -not $voiceDeployed

$voiceNote = if ($rvcSkipped) {
    '> **Note:** this export has no RVC vocal. The draft model''s own vocal (YuE2), `02_vocals_orig`, is the lead (Briar & Brimstone''s default until the artist''s own voice model is trained). It may hold a duet or harmony parts in one stem; they cannot be separated, so treat it as one lead.'
} elseif ($placeholderVoice) {
    "> **Note:** ``01_vocals_rvc`` uses the placeholder voice ``$voiceModel`` (not one deployed with Deploy-VoiceModel.ps1), not the artist's own voice. Treat it as a stand-in."
} else { '' }

$stemLines = foreach ($name in $stems.Keys) {
    $s = $stems[$name]
    $ch = if ($s.channels -eq 1) { 'mono' } else { 'stereo' }
    $role = $StemRoles[$name].Role
    if ($name -eq '02_vocals_orig' -and -not $rvcSkipped) { $role += ' (guide; keep muted)' }
    if ($name -eq $leadVocal) { $role += ' (lead vocal)' }
    "- ``$($s.file)`` — $role, $ch, $($s.duration_sec) s"
}
$trackLines = foreach ($name in $stems.Keys) {
    $s = $stems[$name]
    $extra = @()
    if ($s.channels -eq 1) { $extra += 'mono track' }
    if ($name -eq $leadVocal) { $extra += 'lead' }
    if ($name -eq '02_vocals_orig' -and -not $rvcSkipped) { $extra += 'muted guide' }
    $suffix = if ($extra) { " ($($extra -join ', '))" } else { '' }
    "   - $($StemRoles[$name].Group): ``$name``$suffix"
}
$trackLines = @($trackLines) + '   - FX Sends: none yet (prompt 02 creates them)'
$guideStep = if (-not $rvcSkipped -and $stems.Contains('02_vocals_orig')) { ' Keep `02_vocals_orig` muted: it is the guide take the RVC vocal was made from.' } else { '' }

# Style text from the draft, if the export points back to one.
$style = 'unknown'
if ($meta.source_wav) {
    $draftMetaPath = Join-Path (Split-Path -Parent "$($meta.source_wav)") 'draft_meta.json'
    if (Test-Path -LiteralPath $draftMetaPath) {
        $dm = Get-Content -LiteralPath $draftMetaPath -Raw | ConvertFrom-Json
        $s = if ($dm.style_input) { $dm.style_input } else { $dm.style }
        if ($s) { $style = "$s" }
    }
}

# Step 2 only: measure stem peaks (astats, not volumedetect, which reads float overs as 0 dB) and
# work out the Gainer trim that brings each to about -6 dBFS.
$peakLines = @('(not measured)')
if ($Step -eq 2) {
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    $peakLines = foreach ($name in $stems.Keys) {
        $file = Join-Path $ExportDir $stems[$name].file
        $out = & ffmpeg -hide_banner -nostdin -i $file -af 'astats=measure_overall=Peak_level:measure_perchannel=none' -f null - 2>&1 | Out-String
        if ($LASTEXITCODE -ne 0 -or $out -notmatch 'Peak level dB:\s*(-?[0-9.]+|-inf)') {
            "- ``$name``: peak not measured (ffmpeg failed); trim it by ear to about -6 dBFS"
            continue
        }
        if ($Matches[1] -eq '-inf') { "- ``$name``: silent; leave its Gainer at 0 dB"; continue }
        $peak = [double]::Parse($Matches[1], $inv)
        $trim = [math]::Min(0.0, [math]::Floor((-6 - $peak) * 2) / 2)
        "- ``$name``: peak $($peak.ToString('+0.0;-0.0', $inv)) dBFS → Gainer ``gain`` $($trim.ToString('0.0', $inv)) dB"
    }
}

$values = [ordered]@{
    TRACK_META_PATH  = $metaPath
    EXPORT_DIR       = $ExportDir
    SONG_SLUG        = "$($meta.song_slug)"
    BPM              = $bpm
    KEY_ROOT         = $keyRoot
    SCALE            = $scale
    TIME_SIGNATURE   = $timeSig
    SAMPLE_RATE      = $sampleRate
    STEM_LIST        = ($stemLines -join "`n")
    TRACK_PLAN       = ($trackLines -join "`n")
    LEAD_VOCAL       = $leadVocal
    VOICE_NOTE       = $voiceNote
    GUIDE_VOCAL_STEP = $guideStep
    STYLE            = $style
    STEM_PEAKS       = ($peakLines -join "`n")
    DELAY_MS         = if ($bpm -ne 'unknown') { [math]::Round(30000 / [double]$bpm, 1).ToString([System.Globalization.CultureInfo]::InvariantCulture) + ' ms' } else { '30000 / BPM ms' }
    # Country slapback: a 1/16 note, held inside the classic 90-140 ms window.
    SLAPBACK_MS      = if ($bpm -ne 'unknown') { "$([math]::Clamp([math]::Round(15000 / [double]$bpm), 90, 140)) ms" } else { '110 ms' }
}

# ------------------------------------------------------------------ fill the template
$templateName = if ($Step -eq 1) { '01_init_session.md' } else { '02_hybrid_mix_chain.md' }
$template = Get-Content -LiteralPath (Join-Path $repo "DawPrompts\$templateName") -Raw -Encoding utf8
$prompt = [regex]::Replace($template, '(?s)<!--.*?-->\s*', '')
foreach ($k in $values.Keys) { $prompt = $prompt.Replace("{{$k}}", $values[$k]) }
$left = [regex]::Matches($prompt, '\{\{[A-Z_]+\}\}') | ForEach-Object Value | Select-Object -Unique
if ($left) { throw "Template $templateName has placeholders this script does not fill: $($left -join ', ')" }
$prompt = [regex]::Replace($prompt, "(\r?\n){3,}", "`n`n").Trim() + "`n"

# ------------------------------------------------------------------ checklist
Write-Host ''
Write-Host "Song: $($meta.song_slug)   $bpm BPM   $keyRoot $scale   $timeSig   stems at $sampleRate Hz" -ForegroundColor Cyan
Write-Host "Folder: $ExportDir"
Write-Host ''
if ($Step -eq 1) {
    Write-Host "1. Open MorningDAW with a new project at $sampleRate Hz, and turn on its MCP server (see Docs/MORNINGDAW_MCP_SETUP.md)."
    Write-Host '2. Paste the prompt now on your clipboard into Claude Code (morningdaw connected) or MorningDAW''s Assistant (Ctrl+I).'
    Write-Host "3. If the stems were not imported for you, drag these onto their tracks at bar 1: $(@($stems.Keys | ForEach-Object { "$_.wav" }) -join ', ')."
    Write-Host '   Then right-click 04_bass > Convert > Melody to MIDI, and 03_drums > Convert > Rhythm to MIDI.'
    Write-Host '4. Run this script again with -Step 2 and paste the mix-chain prompt.'
}
else {
    Write-Host '1. Check the bass and drum MIDI tracks from the Convert steps exist.'
    Write-Host '2. Paste the mix-chain prompt now on your clipboard into Claude Code or the Assistant.'
    Write-Host '3. Do anything on its "Do this by hand" list.'
    Write-Host '4. Play the song through once and check the Master LUFS meter: about -14 LUFS, true peak at or below -1.0 dBTP.'
}
Write-Host ''
if ($placeholderVoice) { Write-Host "NOTE: 01_vocals_rvc uses the placeholder voice $voiceModel." -ForegroundColor Yellow }
if ($rvcSkipped) { Write-Host 'NOTE: no RVC vocal in this export; 02_vocals_orig is the lead.' -ForegroundColor Yellow }
if ($bpm -eq 'unknown' -or $keyRoot -eq 'unknown' -or $timeSig -eq 'unknown') { Write-Host 'NOTE: tempo, key or time signature is unknown; the prompt asks for it.' -ForegroundColor Yellow }
foreach ($w in @($meta.warnings)) { if ($w) { Write-Host "WARNING from export: $w" -ForegroundColor Yellow } }

Set-Clipboard -Value $prompt
Write-Host "Copied DawPrompts/$templateName (filled in, $($prompt.Length) characters) to the clipboard." -ForegroundColor Green
if (-not $NoExplorer) { Invoke-Item -LiteralPath $ExportDir }
