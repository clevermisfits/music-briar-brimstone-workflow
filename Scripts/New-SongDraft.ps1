#Requires -Version 7.0
<#
.SYNOPSIS
    Drafts songs with YuE2 (Graph A): plans an editable ABC score, then renders takes from it as
    32-bit float WAVs.

.DESCRIPTION
    YuE2 works in two stages, and this script runs them as separate ComfyUI jobs from
    Workflows\01_draft_yue2_api.json:

      1. Plan. YuE2GenerateABC writes an ABC score (melody, chord symbols, and M: meter, Q: tempo,
         K: key headers) from the style and lyrics. It takes seconds. YuE2 has no BPM, key or
         time-signature inputs: those live in the score. The script compares the score's headers with
         the intended values (from -Bpm/-Key/-TimeSignature or the preset) and re-plans with a new
         seed, up to -PlanAttempts times, until key and meter match. If none match, it keeps the
         closest score and warns. -AbcPath skips planning and uses a score you edited.
      2. Render. YuE2GenerateMusic renders -Variations takes from that one score, each with its own
         seed. Every take's WAV is saved with a copy of the score it came from, so a winning melody
         can be re-rendered in a new style later.

    Output: <MediaRoot>\Drafts\<YYYY-MM-DD-slug>\ with score.abc, take_NN_seed<seed>.wav and .abc, and
    draft_meta.json. The metadata records the values that actually went into the render (the
    score's tempo, key and meter), each take's tempo as measured from its audio, render time, peak
    GPU memory while the take ran (nvidia-smi, whole GPU), and the model and its license.

    The style is a short comma list, the form YuE2's own examples use: language, the preset's style,
    the persona's style, -Style, and the tempo ('<bpm> BPM'). YuE2's docs ask for tempo in the style,
    and a test showed it steers the score's Q: header.

.PARAMETER Title
    Song title; also names the output folder.

.PARAMETER Preset
    A genre preset from Styles\genre_presets.json. It supplies the style, a vocal persona, the
    intended BPM, key and time signature, and the checkpoint. Explicit parameters win. Run with
    -ListPresets to see them.

.PARAMETER Persona
    Vocal persona from Styles\genre_presets.json. Overrides the preset's persona.

.PARAMETER ListPresets
    Print the presets and personas, then exit.

.PARAMETER Bpm
    Intended tempo in quarter notes per minute (what MorningDAW's grid uses), 30-300.

.PARAMETER Key
    Intended key, e.g. 'D minor', 'Dm', 'F#m', 'Bb', 'A dorian'.

.PARAMETER TimeSignature
    Intended meter, e.g. '4/4', '3/4', '6/8'. Default: the preset's, else 4/4.

.PARAMETER Style
    Extra style words appended to the preset's (comma list: 'harmonica, distant thunder').
    Required when neither -Preset nor -Persona is given.

.PARAMETER Language
    Lyric language, written first in the style (default 'English').

.PARAMETER LyricsPath
    Text file with [Verse]/[Chorus] sections separated by blank lines. A bare file name is also looked
    up in Lyrics\.

.PARAMETER Instrumental
    Render with empty lyrics (no -LyricsPath needed). YuE2's docs warn this does not guarantee a
    voice-free take: listen before using one.

.PARAMETER Variations
    Number of takes rendered from the score, each with its own seed (default 3).

.PARAMETER Seed
    Seed for the plan and the first take; later takes use Seed+1, Seed+2, ... Omit for random seeds.

.PARAMETER Mode
    'full' (melody and chords, default) or 'melody' (melody only; YuE2 recommends it for covers).

.PARAMETER Checkpoint
    'int8' (yue2_3b_int8_convrot.safetensors, default, fits 8 GB better), 'bf16'
    (yue2_3b_bf16.safetensors) or a checkpoint file name. Default: the preset's, else the workflow's.

.PARAMETER MaxDuration
    Ceiling in seconds for the render (YuE2 can stop earlier; 0.04-900). Default: the preset's
    max_duration, else 360. A take that runs to the ceiling was cut off and is flagged.

.PARAMETER PlanAttempts
    How many scores to plan, at most, looking for one whose key and meter match (default 3).

.PARAMETER KeepScoreTempo
    Keep the score's own Q: tempo. By default, when it differs from -Bpm (or the preset's) by more than
    3%, Q: is rewritten to -Bpm before rendering: a test showed YuE2 renders at an edited Q: (112 asked,
    112.3 measured). Key and meter are never rewritten (that would change the notes' meaning, not just
    a label).

.PARAMETER AbcPath
    Use this ABC score (for example an edited score.abc) instead of planning one. A bare file name is
    also looked up in Lyrics\.

.PARAMETER PlanOnly
    Plan a score and save it next to the lyric file as <lyric>_seed<seed>.abc, then exit without
    rendering. Edit it and pass it back with -AbcPath.

.PARAMETER ComfyUrl
    ComfyUI URL. Default: ComfyUiUrl from studio.config.local.json.

.EXAMPLE
    pwsh -File Scripts/New-SongDraft.ps1 -Title 'Smoke Test' -Preset dark-country -LyricsPath smoke_test.txt -MaxDuration 45 -Variations 1

.EXAMPLE
    pwsh -File Scripts/New-SongDraft.ps1 -Title 'Every Saint Has a Shovel' -Preset outlaw-blues-rock -LyricsPath every_saint_has_a_shovel.txt -PlanOnly

.EXAMPLE
    pwsh -File Scripts/New-SongDraft.ps1 -Title 'Every Saint Has a Shovel' -Preset outlaw-blues-rock -LyricsPath every_saint_has_a_shovel.txt -AbcPath every_saint_has_a_shovel_seed42.abc -Variations 4

.EXAMPLE
    pwsh -File Scripts/New-SongDraft.ps1 -ListPresets
#>
[CmdletBinding(DefaultParameterSetName = 'Draft')]
param(
    [Parameter(Mandatory, ParameterSetName = 'Draft')][string]$Title,
    [Parameter(ParameterSetName = 'Draft')][string]$Preset,
    [Parameter(ParameterSetName = 'Draft')][string]$Persona,
    [Parameter(Mandatory, ParameterSetName = 'List')][switch]$ListPresets,
    [ValidateRange(30, 300)][int]$Bpm,
    [string]$Key,
    [string]$TimeSignature,
    [string]$Style,
    [string]$Language = 'English',
    [Parameter(ParameterSetName = 'Draft')][string]$LyricsPath,
    [switch]$Instrumental,
    [ValidateRange(1, 16)][int]$Variations = 3,
    [ValidateRange(0, [long]::MaxValue)][long]$Seed = -1,
    [ValidateSet('full', 'melody')][string]$Mode = 'full',
    [string]$Checkpoint,
    [ValidateRange(0.04, 900)][double]$MaxDuration,
    [ValidateRange(1, 10)][int]$PlanAttempts = 3,
    [switch]$KeepScoreTempo,
    [string]$AbcPath,
    [switch]$PlanOnly,
    [string]$ComfyUrl,
    [int]$TimeoutSec = 3600
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'StudioCommon.psm1') -Force

$repo = Get-StudioRepoRoot
$Checkpoints = [ordered]@{ int8 = 'yue2_3b_int8_convrot.safetensors'; bf16 = 'yue2_3b_bf16.safetensors' }
$ModelInfo = [ordered]@{
    model = 'YuE2 (m-a-p/YuE2-3B)'; source = 'https://huggingface.co/m-a-p/YuE2-3B'
    weights_license = 'CC BY-NC 4.0 with the authors'' additional creator permission (MODEL_LICENSE)'
    code_license = 'Apache-2.0'; comfyui_nodes = 'comfy_extras.nodes_yue2 (ComfyUI core)'
}

# ------------------------------------------------------------------ genre presets and personas
$catalog = Get-Content -LiteralPath (Join-Path $repo 'Styles\genre_presets.json') -Raw | ConvertFrom-Json -AsHashtable -Depth 20
if ($ListPresets) {
    Write-Host 'Presets (Styles/genre_presets.json):' -ForegroundColor Cyan
    foreach ($name in $catalog.presets.Keys) {
        $p = $catalog.presets[$name]
        Write-Host ("  {0,-22} {1} BPM ({2}-{3}), {4}, {5}, persona {6}" -f $name, $p.bpm, $p.bpm_range[0], $p.bpm_range[1], $p.key, $p.time_signature, $p.persona)
        Write-Host "  $(' ' * 22) $($p.description)"
    }
    Write-Host 'Personas:' -ForegroundColor Cyan
    foreach ($name in $catalog.personas.Keys) { Write-Host ("  {0,-22} {1}" -f $name, $catalog.personas[$name].description) }
    return
}

$presetDef = $null
if ($Preset) {
    $presetDef = $catalog.presets[$Preset]
    if (-not $presetDef) { throw "Preset '$Preset' not found. Options: $($catalog.presets.Keys -join ', ')" }
    if (-not $PSBoundParameters.ContainsKey('Bpm')) { $Bpm = $presetDef.bpm }
    if (-not $Key) { $Key = $presetDef.key }
    if (-not $TimeSignature) { $TimeSignature = $presetDef.time_signature }
    if (-not $Persona) { $Persona = $presetDef.persona }
    if (-not $Checkpoint -and $presetDef.checkpoint) { $Checkpoint = $presetDef.checkpoint }
    if (-not $PSBoundParameters.ContainsKey('MaxDuration') -and $presetDef.max_duration) { $MaxDuration = $presetDef.max_duration }
    $lo, $hi = $presetDef.bpm_range
    if ($Bpm -lt $lo -or $Bpm -gt $hi) { Write-Host "Note: $Bpm BPM is outside $Preset's usual $lo-$hi BPM." -ForegroundColor Yellow }
}
$personaDef = $null
if ($Persona) {
    $personaDef = $catalog.personas[$Persona]
    if (-not $personaDef) { throw "Persona '$Persona' not found. Options: $($catalog.personas.Keys -join ', ')" }
}
if (-not $TimeSignature) { $TimeSignature = '4/4' }
if (-not $MaxDuration) { $MaxDuration = 360 }
if ($TimeSignature -notmatch '^\s*(\d+)\s*/\s*(\d+)\s*$') { throw "Time signature '$TimeSignature' not understood; use e.g. '4/4' or '6/8'." }
$TimeSignature = "$($Matches[1])/$($Matches[2])"
$keySpec = $null
if ($Key) {
    $keySpec = ConvertTo-KeySpec $Key
    if (-not $keySpec) { throw "Key '$Key' not understood. Use forms like 'D minor', 'Dm', 'F#m', 'Bb' or 'A dorian'." }
}

# Style: a short comma list, the shape of YuE2's own examples.
# An instrumental take has no singer, so it gets 'instrumental' instead of the persona's voice.
$voicePart = if ($Instrumental) { 'instrumental' } else { $personaDef.style }
$styleParts = @($presetDef.style, $voicePart, $Style) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } |
    ForEach-Object { $_.Trim().Trim(',').Trim() }
if (-not $styleParts) { throw 'Give -Style, -Preset or -Persona so YuE2 has a style.' }
$styleList = @()
if ($Language) { $styleList += $Language.Trim() }
$styleList += $styleParts
if ($Bpm) { $styleList += "$Bpm BPM" }
$styleText = $styleList -join ', '

# ------------------------------------------------------------------ lyrics
$lyrics = ''
$lyricsFile = $null
if ($Instrumental) {
    if ($LyricsPath) { throw 'Give -LyricsPath or -Instrumental, not both.' }
}
else {
    if (-not $LyricsPath) { throw 'Give -LyricsPath (or -Instrumental for empty lyrics).' }
    $lyricsFile = Resolve-StudioPath $LyricsPath
    if (-not (Test-Path -LiteralPath $lyricsFile -PathType Leaf)) {
        $inLyrics = Join-Path $repo "Lyrics\$LyricsPath"
        if (Test-Path -LiteralPath $inLyrics -PathType Leaf) { $lyricsFile = $inLyrics } else { throw "Lyrics file not found: $LyricsPath" }
    }
    $lyrics = (Get-Content -LiteralPath $lyricsFile -Raw -Encoding utf8).Trim()
    if (-not $lyrics) { throw "Lyrics file is empty: $lyricsFile" }
}
$lyricWarnings = @(if ($lyrics) { Test-LyricSheet $lyrics })
foreach ($w in $lyricWarnings) { Write-Host "Lyric warning: $w" -ForegroundColor Yellow }

$score = $null; $scoreSource = 'planned'
if ($AbcPath) {
    if ($PlanOnly) { throw '-PlanOnly plans a new score; it cannot be combined with -AbcPath.' }
    $abcFile = Resolve-StudioPath $AbcPath
    if (-not (Test-Path -LiteralPath $abcFile -PathType Leaf)) {
        $inLyrics = Join-Path $repo "Lyrics\$AbcPath"
        if (Test-Path -LiteralPath $inLyrics -PathType Leaf) { $abcFile = $inLyrics } else { throw "ABC file not found: $AbcPath" }
    }
    $score = (Get-Content -LiteralPath $abcFile -Raw -Encoding utf8).Trim()
    if (-not $score) { throw "ABC file is empty: $abcFile" }
    $scoreSource = "file: $abcFile"
}

# ------------------------------------------------------------------ server, workflow, checkpoint
$config = Get-StudioConfig
if (-not $ComfyUrl) { $ComfyUrl = $config.ComfyUiUrl }
$outputDir = Resolve-StudioPath (Get-StudioConfigValue $config 'ComfyUiOutputDir')
if (-not $outputDir) { $outputDir = Join-Path (Resolve-StudioPath $config.ComfyUiRoot) 'output' }
$workflowPath = Join-Path $repo 'Workflows\01_draft_yue2_api.json'
$template = Import-ComfyWorkflow $workflowPath
$id = @{}
foreach ($t in 'Checkpoint', 'Generate ABC', 'ABC Out', 'Generate Music', 'Sampler', 'Save Draft') { $id[$t] = Find-ComfyNode $template $t }

if (-not $Checkpoint) { $Checkpoint = $template[$id['Checkpoint']]['inputs']['ckpt_name'] }
$ckpt = if ($Checkpoints.Contains($Checkpoint)) { $Checkpoints[$Checkpoint] } else { $Checkpoint }
if ($ckpt -notmatch '^yue2_') { throw "Checkpoint '$ckpt' is not a YuE2 checkpoint. Use int8, bf16 or a yue2_*.safetensors name." }
$stats = Assert-ComfyServer $ComfyUrl
# Ask the server which checkpoints it can load: ComfyUI searches several model folders (the shared
# models folder and the install's own models\checkpoints), so a single path check is not enough.
$ckptInfo = Invoke-RestMethod -Uri ($ComfyUrl.TrimEnd('/') + '/object_info/CheckpointLoaderSimple') -TimeoutSec 60
$ckptSpec = $ckptInfo.CheckpointLoaderSimple.input.required.ckpt_name
$available = if ($ckptSpec[0] -is [string] -and $ckptSpec[0] -eq 'COMBO') { @($ckptSpec[1].options) } else { @($ckptSpec[0]) }
if ($available -notcontains $ckpt) { throw "ComfyUI does not list checkpoint '$ckpt'. YuE2 checkpoints it has: $((@($available | Where-Object { $_ -match '^yue2_' }) -join ', '))" }

if ($Seed -ge 0) { $seeds = @(0..($Variations - 1) | ForEach-Object { $Seed + $_ }); $planSeed = $Seed }
else {
    $set = [System.Collections.Generic.HashSet[long]]::new()
    while ($set.Count -lt $Variations + 1) { $null = $set.Add([System.Random]::Shared.NextInt64(0, 4294967296)) }
    $all = @($set); $planSeed = $all[0]; $seeds = @($all[1..$Variations])
}

# GPU memory sampling (whole GPU, all processes) while a job runs.
$nvsmi = Get-Command nvidia-smi -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
$script:gpuPeak = 0
$poll = {
    if (-not $nvsmi) { return }
    $v = @(& $nvsmi.Source --query-gpu=memory.used --format=csv,noheader,nounits 2>$null) | Select-Object -First 1
    if ("$v".Trim() -match '^\d+$' -and [int]$v -gt $script:gpuPeak) { $script:gpuPeak = [int]$v }
}
function Get-RunSeconds {
    # Execution time of a finished prompt, from ComfyUI's own execution_start/success timestamps.
    param($History)
    $msgs = @($History.status.messages)
    $s = ($msgs | Where-Object { $_[0] -eq 'execution_start' } | Select-Object -First 1)
    $e = ($msgs | Where-Object { $_[0] -in 'execution_success', 'execution_error' } | Select-Object -Last 1)
    if ($s -and $e) { [math]::Round(([double]$e[1].timestamp - [double]$s[1].timestamp) / 1000.0, 1) } else { $null }
}
function Get-PreviewText {
    param($History, [string]$NodeId)
    $o = $History.outputs.$NodeId
    if ($o -and $o.text) { "$(@($o.text)[0])" } else { $null }
}
function Test-ScoreMatch {
    param($Header)
    [pscustomobject]@{
        Key   = (-not $keySpec) -or ($Header.KeyName -eq $keySpec.Name)
        Meter = ($Header.Meter -replace '\s', '') -eq $TimeSignature
    }
}

$slug = ConvertTo-StudioSlug $Title
$runId = "$(Get-Date -Format 'yyyyMMdd-HHmmss')-$slug"
Write-Host "Style: $styleText"
Write-Host ("Intended: {0} BPM, {1}, {2}. Checkpoint {3}, mode {4}, ceiling {5} s." -f $(if ($Bpm) { $Bpm } else { '?' }), $(if ($keySpec) { $keySpec.Name } else { 'any key' }), $TimeSignature, $ckpt, $Mode, $MaxDuration)
Invoke-ComfyFree $ComfyUrl

# ------------------------------------------------------------------ 1. plan the score
$plans = [System.Collections.Generic.List[object]]::new()
if (-not $score) {
    for ($a = 0; $a -lt $PlanAttempts; $a++) {
        $wf = Import-ComfyWorkflow $workflowPath
        $keep = @($id['Checkpoint'], $id['Generate ABC'], $id['ABC Out'])
        foreach ($n in @($wf.Keys)) { if ($n -notin $keep) { $wf.Remove($n) } }
        $wf[$id['Checkpoint']]['inputs']['ckpt_name'] = $ckpt
        $g = $wf[$id['Generate ABC']]['inputs']
        $g['style'] = $styleText; $g['lyrics'] = $lyrics; $g['seed'] = $planSeed + $a; $g['mode'] = $Mode
        $script:gpuPeak = 0
        $hist = Wait-ComfyPrompt -Url $ComfyUrl -PromptId (Submit-ComfyPrompt $ComfyUrl $wf) -TimeoutSec $TimeoutSec -Activity "Score plan $($a + 1)" -OnPoll $poll
        $abc = Get-PreviewText $hist $id['ABC Out']
        if (-not $abc) { throw 'YuE2GenerateABC returned no score. Check the ComfyUI log.' }
        $h = Get-AbcHeader $abc
        $m = Test-ScoreMatch $h
        $plans.Add([pscustomobject]@{ Seed = $planSeed + $a; Abc = $abc.Trim(); Header = $h; Match = $m; Seconds = (Get-RunSeconds $hist); GpuPeakMiB = $script:gpuPeak })
        Write-Host ("  plan seed {0}: K:{1} M:{2} Q:{3} ({4} s){5}" -f ($planSeed + $a), $h.Key, $h.Meter, $h.Tempo, (Get-RunSeconds $hist), $(if ($m.Key -and $m.Meter) { '  match' } else { '' }))
        if ($m.Key -and $m.Meter) { break }
    }
    $pick = ($plans | Where-Object { $_.Match.Key -and $_.Match.Meter } | Select-Object -First 1)
    if (-not $pick) { $pick = ($plans | Where-Object { $_.Match.Meter } | Select-Object -First 1) }
    if (-not $pick) { $pick = ($plans | Where-Object { $_.Match.Key } | Select-Object -First 1) }
    if (-not $pick) { $pick = $plans[0] }
    $score = $pick.Abc
    $scoreSource = "planned (seed $($pick.Seed))"
}

$header = Get-AbcHeader $score
$match = Test-ScoreMatch $header
$scoreWarnings = [System.Collections.Generic.List[string]]::new()
if (-not $match.Key) { $scoreWarnings.Add("The score is in $($header.KeyName) (K:$($header.Key)), not $($keySpec.Name). Re-plan (-PlanAttempts), edit the notes, or accept it.") }
if (-not $match.Meter) { $scoreWarnings.Add("The score is in M:$($header.Meter), not $TimeSignature. Re-plan or accept it; the meter is not rewritten.") }
$tempoRewritten = $false
if ($Bpm -and $header.QuarterBpm -and [math]::Abs($header.QuarterBpm - $Bpm) / $Bpm -gt 0.03) {
    if (-not $KeepScoreTempo) {
        $score = Set-AbcTempo $score $Bpm
        $tempoRewritten = $true
        Write-Host "Score tempo Q:$($header.Tempo) rewritten for $Bpm BPM (-KeepScoreTempo keeps it)." -ForegroundColor Cyan
        $header = Get-AbcHeader $score
    }
    else { $scoreWarnings.Add("The score's tempo is Q:$($header.Tempo) ($($header.QuarterBpm) quarter-note BPM), not $Bpm (kept: -KeepScoreTempo).") }
}
if (-not $header.Tempo) { $scoreWarnings.Add('The score has no Q: tempo; the DAW tempo will come from the measured audio tempo.') }
foreach ($w in $scoreWarnings) { Write-Host "Score warning: $w" -ForegroundColor Yellow }

if ($PlanOnly) {
    $base = if ($lyricsFile) { Join-Path (Split-Path -Parent $lyricsFile) ([IO.Path]::GetFileNameWithoutExtension($lyricsFile)) } else { Join-Path $repo "Lyrics\$slug" }
    $abcOut = "{0}_seed{1}.abc" -f $base, $pick.Seed
    [System.IO.File]::WriteAllText($abcOut, $score + "`n", [System.Text.UTF8Encoding]::new($false))
    Write-Host ''
    Write-Host "Score: $abcOut" -ForegroundColor Green
    Write-Host 'Edit it if you like, then render takes from it with -AbcPath.'
    return
}

# ------------------------------------------------------------------ 2. render takes
$draftsRoot = Join-Path (Resolve-StudioPath $config.MediaRoot) 'Drafts'
$destDir = Join-Path $draftsRoot "$(Get-Date -Format 'yyyy-MM-dd')-$slug"
$n = 2
while (Test-Path -LiteralPath $destDir) { $destDir = Join-Path $draftsRoot "$(Get-Date -Format 'yyyy-MM-dd')-$slug-$n"; $n++ }
New-Item -ItemType Directory -Force -Path $destDir | Out-Null
[System.IO.File]::WriteAllText((Join-Path $destDir 'score.abc'), $score + "`n", [System.Text.UTF8Encoding]::new($false))

Write-Host "Rendering $Variations take(s) of '$Title' from the score ($scoreSource): K:$($header.Key) M:$($header.Meter) Q:$($header.Tempo)"
$jobs = for ($i = 0; $i -lt $Variations; $i++) {
    $wf = Import-ComfyWorkflow $workflowPath
    $wf.Remove($id['Generate ABC']); $wf.Remove($id['ABC Out'])
    $wf[$id['Checkpoint']]['inputs']['ckpt_name'] = $ckpt
    $g = $wf[$id['Generate Music']]['inputs']
    $g['style'] = $styleText; $g['lyrics'] = $lyrics; $g['abc'] = $score; $g['seed'] = $seeds[$i]; $g['mode'] = $Mode; $g['max_duration'] = $MaxDuration
    $wf[$id['Sampler']]['inputs']['seed'] = $seeds[$i]
    $wf[$id['Save Draft']]['inputs']['filename_prefix'] = "music-briar-brimstone/$runId/take{0:D2}" -f ($i + 1)
    [pscustomobject]@{ Take = $i + 1; Seed = $seeds[$i]; PromptId = (Submit-ComfyPrompt $ComfyUrl $wf) }
}

$takes = foreach ($job in $jobs) {
    $script:gpuPeak = 0
    $hist = Wait-ComfyPrompt -Url $ComfyUrl -PromptId $job.PromptId -TimeoutSec $TimeoutSec -Activity "Take $($job.Take)/$Variations" -OnPoll $poll
    $files = @(Get-ComfyOutputFiles -History $hist -OutputDir $outputDir | Where-Object { Test-Path -LiteralPath $_.Path })
    # HighQualityAudioSaver reports success even when a write fails, so require the file itself.
    if ($files.Count -ne 1) { throw "Take $($job.Take): expected 1 WAV from ComfyUI, found $($files.Count). Check the ComfyUI log." }
    $info = Get-AudioStreamInfo $files[0].Path
    if ($info.Codec -ne 'pcm_f32le') { throw "Take $($job.Take): expected 32-bit float WAV, got $($info.Codec)." }
    $name = 'take_{0:D2}_seed{1}' -f $job.Take, $job.Seed
    Copy-Item -LiteralPath $files[0].Path -Destination (Join-Path $destDir "$name.wav")
    [System.IO.File]::WriteAllText((Join-Path $destDir "$name.abc"), $score + "`n", [System.Text.UTF8Encoding]::new($false))
    $tempo = Measure-AudioTempo (Join-Path $destDir "$name.wav")
    $measured = if ($tempo.Bpm -gt 0) { $tempo.Bpm } else { $null }
    $hitCeiling = $info.Duration -ge $MaxDuration - 0.5
    $secs = Get-RunSeconds $hist
    # Does the audio follow the score's tempo? Onset estimates can land on half or double the pulse.
    $tempoAgrees = $null
    if ($measured -and $header.QuarterBpm) {
        $tempoAgrees = [bool](@(1.0, 0.5, 2.0, 1.5, (2.0 / 3)) | Where-Object { [math]::Abs($measured / ($header.QuarterBpm * $_) - 1) -le 0.04 })
    }
    Write-Host ("  take {0}: {1}.wav ({2} Hz, {3} ch, {4} s, measured {5} BPM, rendered in {6} s, GPU peak {7} MiB){8}" -f $job.Take, $name, $info.SampleRate, $info.Channels, $info.Duration, $measured, $secs, $script:gpuPeak, $(if ($hitCeiling) { '  CUT OFF at the ceiling' } else { '' }))
    if ($tempoAgrees -eq $false) { Write-Host "    Measured tempo $measured BPM does not match the score's $($header.QuarterBpm) BPM (or a half/double of it); check the grid by ear." -ForegroundColor Yellow }
    [ordered]@{ take = $job.Take; seed = $job.Seed; file = "$name.wav"; abc = "$name.abc"; prompt_id = $job.PromptId
                sample_rate = $info.SampleRate; channels = $info.Channels; duration_sec = $info.Duration; format = 'WAV 32-bit float'
                measured_bpm = $measured; measured_bpm_confidence = $tempo.Confidence; measured_matches_score = $tempoAgrees
                hit_duration_ceiling = $hitCeiling; render_sec = $secs; gpu_mem_peak_mib = $script:gpuPeak }
}

# ------------------------------------------------------------------ metadata
$measuredAll = @($takes | ForEach-Object { $_.measured_bpm } | Where-Object { $_ })
$bpmUsed = $header.QuarterBpm; $bpmSource = 'score Q: header'
if (-not $bpmUsed -and $measuredAll.Count) { $bpmUsed = ($measuredAll | Sort-Object)[[int][math]::Floor($measuredAll.Count / 2)]; $bpmSource = 'measured from audio (Measure-AudioTempo, onset autocorrelation)' }
$gm = $template[$id['Generate Music']]['inputs']; $ga = $template[$id['Generate ABC']]['inputs']; $smp = $template[$id['Sampler']]['inputs']
$lyricsRef = if ($lyricsFile -and $lyricsFile.StartsWith($repo, [System.StringComparison]::OrdinalIgnoreCase)) { $lyricsFile.Substring($repo.Length).TrimStart('\').Replace('\', '/') } else { $lyricsFile }
$meta = [ordered]@{
    title             = $Title
    slug              = $slug
    created           = (Get-Date).ToString('o')
    bpm               = $bpmUsed
    bpm_source        = $bpmSource
    key               = $header.KeyName
    time_signature    = $header.Meter
    intended          = [ordered]@{ bpm = $(if ($Bpm) { $Bpm } else { $null }); key = $(if ($keySpec) { $keySpec.Name } else { $null }); time_signature = $TimeSignature }
    score             = [ordered]@{ file = 'score.abc'; source = $scoreSource; header = $header; tempo_rewritten = $tempoRewritten; key_matches = $match.Key; meter_matches = $match.Meter
                                    plans = @($plans | ForEach-Object { [ordered]@{ seed = $_.Seed; key = $_.Header.Key; meter = $_.Header.Meter; tempo = $_.Header.Tempo; plan_sec = $_.Seconds; gpu_mem_peak_mib = $_.GpuPeakMiB } }) }
    score_warnings    = @($scoreWarnings)
    preset            = if ($Preset) { $Preset } else { $null }
    persona           = if ($Persona) { $Persona } else { $null }
    language          = $Language
    style             = $styleText
    instrumental      = [bool]$Instrumental
    lyric_warnings    = @($lyricWarnings)
    lyrics_path       = $lyricsRef
    lyrics            = $lyrics
    max_duration_sec  = $MaxDuration
    takes             = @($takes)
    generator         = [ordered]@{
        model = $ModelInfo.model; model_source = $ModelInfo.source; weights_license = $ModelInfo.weights_license; code_license = $ModelInfo.code_license
        comfyui_nodes = $ModelInfo.comfyui_nodes; workflow = 'Workflows/01_draft_yue2_api.json'; checkpoint = $ckpt; mode = $Mode
        abc_sampling = [ordered]@{ max_abc_tokens = $ga['max_abc_tokens']; temperature = $ga['temperature']; top_p = $ga['top_p']; top_k = $ga['top_k']; repetition_penalty = $ga['repetition_penalty'] }
        music_sampling = [ordered]@{ temperature = $gm['temperature']; top_p = $gm['top_p']; top_k = $gm['top_k']; repetition_penalty = $gm['repetition_penalty']; cfg_scale = $gm['cfg_scale'] }
        steps = $smp['steps']; cfg = $smp['cfg']; sampler = $smp['sampler_name']; scheduler = $smp['scheduler']
        comfyui_version = $stats.system.comfyui_version
        gpu = (($stats.devices | Select-Object -First 1).name)
        gpu_mem_note = 'gpu_mem_peak_mib is nvidia-smi memory.used for the whole GPU (all processes), sampled every ~2 s while the job ran.'
    }
}
$metaPath = Join-Path $destDir 'draft_meta.json'
[System.IO.File]::WriteAllText($metaPath, ($meta | ConvertTo-Json -Depth 10) + "`n", [System.Text.UTF8Encoding]::new($false))

Write-Host ''
Write-Host "Drafts: $destDir" -ForegroundColor Green
Write-Host 'Pick the best take, then run Scripts/Export-SongStems.ps1 -InputWav <take>.'
