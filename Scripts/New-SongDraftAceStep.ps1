#Requires -Version 7.0
<#
.SYNOPSIS
    Fallback drafter: generates song drafts with ACE-Step 1.5 and saves them as 32-bit float WAVs.

.DESCRIPTION
    Graph A drafts with YuE2 (New-SongDraft.ps1) since 2026-12-04. This ACE-Step script is kept for
    side-by-side comparisons and for songs YuE2 cannot sing well; it reads its own prose presets from
    Styles\acestep_presets.json and checks lyrics against ACE-Step's rules (Lyrics\README.md).

    Loads Workflows\01_draft_acestep_api.json, fills in the style, lyrics, BPM, key, time signature,
    duration and a distinct random seed per variation, queues each variation on ComfyUI, waits for
    them, and copies the WAVs to <MediaRoot>\Drafts\<YYYY-MM-DD-slug>\take_NN_seed<seed>.wav with a
    draft_meta.json describing every take.

    Sampler settings come from the workflow file (taken from ComfyUI's official ACE-Step 1.5
    template). The caption is built as prose in the order ACE-Step's official examples use: the
    preset's style sentence, the persona sentence, the preset's production sentence, then -Style.

    ComfyUI makes ACE-Step fill the whole duration, so a duration longer than the lyric needs ends in
    a long instrumental vamp. Unless -Duration is given, the duration is estimated from the lyric's
    syllable count and the preset's syllables_per_sec (see Set-SongEnd.ps1 for the measured rate).
    The lyric is also checked against ACE-Step's guidance (6-10 syllables a line, known section tags,
    an ending tag) and any problems are printed as warnings.

.PARAMETER Title
    Song title; also names the output folder.

.PARAMETER Preset
    A genre preset from Styles\acestep_presets.json (dark-country, outlaw-blues-rock, southern-gothic,
    appalachian-outlaw, murder-ballad, brimstone-gospel). It supplies the style caption, a vocal persona,
    default BPM, key and time signature, and the singing rate used to size the duration; any of those
    given explicitly wins. Run with -ListPresets to see them.

.PARAMETER Persona
    Vocal persona from Styles\acestep_presets.json: male-baritone, male-growl, female-alto or duet.
    Overrides the preset's persona; also usable without a preset.

.PARAMETER ListPresets
    Print the presets and personas, then exit.

.PARAMETER Bpm
    Tempo, 10-300. Required unless -Preset gives one.

.PARAMETER Key
    Key, e.g. 'A minor', 'Am', 'F#m', 'Bb', 'Eb major'. Required unless -Preset gives one.

.PARAMETER TimeSignature
    '4/4', '3/4', '6/8' or '2/4' (default: the preset's, else 4/4). ACE-Step 1.5 supports beats-per-bar
    2, 3, 4 and 6.

.PARAMETER Duration
    Length in seconds (max 1000). Default: estimated from the lyric (see -SyllablesPerSec).

.PARAMETER SyllablesPerSec
    Singing rate for the duration estimate. Default: the preset's syllables_per_sec, else 3.3.

.PARAMETER Style
    Style caption (genre, instruments, mood, vocal description). With -Preset or -Persona it is appended
    to their text, so use it for song-specific touches; a short sentence reads best ('A harmonica
    answers the vocal and thunder rolls in the intro.'). Required when neither -Preset nor -Persona is
    given. Keep key and BPM words out of it; they belong in -Key and -Bpm.

.PARAMETER LyricsPath
    Text file with structured lyrics ([Intro], [Verse], [Chorus], ...). A bare file name is also
    looked up in Lyrics\.

.PARAMETER Language
    Lyrics language code (default 'en').

.PARAMETER Variations
    Number of takes, each with its own seed (default 5; ACE-Step quality varies a lot by seed, and
    the official guidance is to screen 2-8 takes by ear).

.PARAMETER Seed
    Seed for the first take; later takes use Seed+1, Seed+2, ... Omit for random seeds.

.PARAMETER DryVocalCue
    Append a close-miked, clean-production sentence to the caption to help stem separation. Off by
    default: it works against the genre's roomy sound.

.PARAMETER PlanOnly
    Print the caption, the duration estimate and the lyric warnings, then exit without drafting.

.PARAMETER ComfyUrl
    ComfyUI URL. Default: ComfyUiUrl from studio.config.local.json.

.EXAMPLE
    pwsh -File Scripts/New-SongDraftAceStep.ps1 -Title 'Pretty Polly' -Preset murder-ballad -LyricsPath pretty_polly_traditional.txt

.EXAMPLE
    pwsh -File Scripts/New-SongDraftAceStep.ps1 -Title 'Where the Briar Grows' -Preset southern-gothic -Persona duet -Bpm 72 -LyricsPath where_the_briar_grows.txt

.EXAMPLE
    pwsh -File Scripts/New-SongDraftAceStep.ps1 -Title 'Every Saint Has a Shovel' -Preset outlaw-blues-rock -LyricsPath every_saint_has_a_shovel.txt -PlanOnly

.EXAMPLE
    pwsh -File Scripts/New-SongDraftAceStep.ps1 -ListPresets
#>
[CmdletBinding(DefaultParameterSetName = 'Draft')]
param(
    [Parameter(Mandatory, ParameterSetName = 'Draft')][string]$Title,
    [Parameter(ParameterSetName = 'Draft')][string]$Preset,
    [Parameter(ParameterSetName = 'Draft')][string]$Persona,
    [Parameter(Mandatory, ParameterSetName = 'List')][switch]$ListPresets,
    [ValidateRange(10, 300)][int]$Bpm,
    [string]$Key,
    [string]$TimeSignature,
    [ValidateRange(1, 1000)][double]$Duration,
    [ValidateRange(1, 8)][double]$SyllablesPerSec,
    [string]$Style,
    [Parameter(Mandatory, ParameterSetName = 'Draft')][string]$LyricsPath,
    [string]$Language = 'en',
    [ValidateRange(1, 16)][int]$Variations = 5,
    [ValidateRange(0, [long]::MaxValue)][long]$Seed = -1,
    [switch]$DryVocalCue,
    [switch]$PlanOnly,
    [string]$ComfyUrl,
    [int]$TimeoutSec = 1800
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'StudioCommon.psm1') -Force

$VocalCues = 'The lead vocal is intimate and close-miked, and the production is clean and direct.'
$DefaultSyllablesPerSec = 3.3
$repo = Get-StudioRepoRoot

# ------------------------------------------------------------------ genre presets and personas
$presetFile = Join-Path $repo 'Styles\acestep_presets.json'
$catalog = Get-Content -LiteralPath $presetFile -Raw | ConvertFrom-Json -AsHashtable -Depth 20
if ($ListPresets) {
    Write-Host 'Presets (Styles/acestep_presets.json):' -ForegroundColor Cyan
    foreach ($name in $catalog.presets.Keys) {
        $p = $catalog.presets[$name]
        Write-Host ("  {0,-20} {1} BPM ({2}-{3}), {4}, {5}, {6} syll/s, persona {7}" -f $name, $p.bpm, $p.bpm_range[0], $p.bpm_range[1], $p.key, $p.time_signature, $p.syllables_per_sec, $p.persona)
        Write-Host "  $(' ' * 20) $($p.description)"
    }
    Write-Host 'Personas:' -ForegroundColor Cyan
    foreach ($name in $catalog.personas.Keys) { Write-Host ("  {0,-20} {1}" -f $name, $catalog.personas[$name].description) }
    return
}

$presetDef = $null
if ($Preset) {
    $presetDef = $catalog.presets[$Preset]
    if (-not $presetDef) { throw "Preset '$Preset' not found. Options: $($catalog.presets.Keys -join ', ')" }
    if (-not $PSBoundParameters.ContainsKey('Bpm')) { $Bpm = $presetDef.bpm }
    if (-not $Key) { $Key = $presetDef.key }
    if (-not $TimeSignature) { $TimeSignature = $presetDef.time_signature }
    if (-not $SyllablesPerSec -and $presetDef.syllables_per_sec) { $SyllablesPerSec = $presetDef.syllables_per_sec }
    if (-not $Persona) { $Persona = $presetDef.persona }
    $lo, $hi = $presetDef.bpm_range
    if ($Bpm -lt $lo -or $Bpm -gt $hi) { Write-Host "Note: $Bpm BPM is outside $Preset's usual $lo-$hi BPM." -ForegroundColor Yellow }
}
$personaDef = $null
if ($Persona) {
    $personaDef = $catalog.personas[$Persona]
    if (-not $personaDef) { throw "Persona '$Persona' not found. Options: $($catalog.personas.Keys -join ', ')" }
}
if (-not $TimeSignature) { $TimeSignature = '4/4' }
if (-not $SyllablesPerSec) { $SyllablesPerSec = $DefaultSyllablesPerSec }
if (-not $Bpm) { throw 'Give -Bpm, or a -Preset that sets one.' }
if (-not $Key) { throw 'Give -Key, or a -Preset that sets one.' }
# Caption as prose, in the official examples' order: genre and instruments, singer, production, extras.
$styleParts = @($presetDef.style, $personaDef.style, $presetDef.production, $Style) |
    Where-Object { -not [string]::IsNullOrWhiteSpace($_) } |
    ForEach-Object { $s = $_.Trim().TrimEnd(','); if ($s -notmatch '[.!?]$') { $s += '.' }; $s }
if (-not $styleParts) { throw 'Give -Style, -Preset or -Persona so ACE-Step has a style caption.' }
$Style = $styleParts -join ' '

$config = Get-StudioConfig
if (-not $ComfyUrl) { $ComfyUrl = $config.ComfyUiUrl }
$outputDir = Resolve-StudioPath (Get-StudioConfigValue $config 'ComfyUiOutputDir')
if (-not $outputDir) { $outputDir = Join-Path (Resolve-StudioPath $config.ComfyUiRoot) 'output' }
$schemas = Get-Content -LiteralPath (Join-Path $repo 'Workflows\node_schemas.json') -Raw | ConvertFrom-Json -AsHashtable -Depth 100
$workflowPath = Join-Path $repo 'Workflows\01_draft_acestep_api.json'
$template = Import-ComfyWorkflow $workflowPath

function Select-Allowed {
    # Returns the schema's own option matching $Value (keeps its type), or throws listing the options.
    param([string]$Class, [string]$InputName, [string]$Value, [string]$Label)
    $allowed = Find-SchemaComboValues -Schemas $schemas -ClassType $Class -InputName $InputName
    $match = $allowed | Where-Object { "$_" -eq $Value } | Select-Object -First 1
    if ($null -eq $match) { throw "$Label '$Value' is not supported. Options: $($allowed -join ', ')" }
    $match
}

# ------------------------------------------------------------------ validate inputs
$k = ($Key.Trim() -replace '♯', '#' -replace '♭', 'b')
if ($k -notmatch '^(?<note>[A-Ga-g])(?<acc>[#b]?)\s*(?<mode>m|min|minor|maj|major|M)?$') {
    throw "Key '$Key' not understood. Use forms like 'A minor', 'Am', 'F#m', 'Bb' or 'Eb major'."
}
$mode = if ($Matches['mode'] -in 'm', 'min', 'minor') { 'minor' } else { 'major' }
$keyscale = Select-Allowed 'TextEncodeAceStepAudio1.5' 'keyscale' ("{0}{1} {2}" -f $Matches['note'].ToUpper(), $Matches['acc'], $mode) 'Key'

if ($TimeSignature -notmatch '^\s*(\d+)\s*(/\s*\d+)?\s*$') { throw "Time signature '$TimeSignature' not understood; use e.g. '4/4' or '6/8'." }
$timesig = Select-Allowed 'TextEncodeAceStepAudio1.5' 'timesignature' $Matches[1] 'Beats per bar'
$language = Select-Allowed 'TextEncodeAceStepAudio1.5' 'language' $Language.ToLowerInvariant() 'Language'

$lyricsFile = Resolve-StudioPath $LyricsPath
if (-not (Test-Path -LiteralPath $lyricsFile -PathType Leaf)) {
    $inLyrics = Join-Path $repo "Lyrics\$LyricsPath"
    if (Test-Path -LiteralPath $inLyrics -PathType Leaf) { $lyricsFile = $inLyrics } else { throw "Lyrics file not found: $LyricsPath" }
}
$lyrics = (Get-Content -LiteralPath $lyricsFile -Raw -Encoding utf8).Trim()
if (-not $lyrics) { throw "Lyrics file is empty: $lyricsFile" }

$tags = $Style.Trim()
if ($DryVocalCue -and $tags -notmatch [regex]::Escape($VocalCues)) { $tags = "$tags $VocalCues" }

# ------------------------------------------------------------------ caption and lyric checks
$captionWarnings = [System.Collections.Generic.List[string]]::new()
if ($tags.Length -gt 512) { $captionWarnings.Add("The caption is $($tags.Length) characters; ACE-Step's limit is 512.") }
if ($tags -match '(?i)\b(\d+\s*bpm|bpm|major key|minor key|in [A-G][#b]? (major|minor))\b') {
    $captionWarnings.Add("The caption names a key or tempo ('$($Matches[0])'); put those in -Key/-Bpm only.")
}
if ($tags -match "(?i)\b(no|without|don't|never)\s+\w+") {
    $captionWarnings.Add("The caption has a negation ('$($Matches[0])'); describe the arrangement you want instead (e.g. 'a sparse voice-and-guitar arrangement').")
}
$lyricWarnings = @(Test-AceStepLyricSheet $lyrics)

$durationSource = 'explicit'
$estimate = Get-LyricDurationEstimate -Lyrics $lyrics -SyllablesPerSec $SyllablesPerSec -Bpm $Bpm -BeatsPerBar ([int]$timesig)
if (-not $PSBoundParameters.ContainsKey('Duration')) { $Duration = $estimate.Seconds; $durationSource = 'lyric estimate' }
elseif ($Duration -lt $estimate.Seconds - 15) {
    $lyricWarnings += "-Duration $Duration s is well under the lyric's estimate of $($estimate.Seconds) s; lines may be rushed or dropped."
}
elseif ($Duration -gt $estimate.Seconds + 30) {
    $lyricWarnings += "-Duration $Duration s is well over the lyric's estimate of $($estimate.Seconds) s; expect a long instrumental tail (trim it with Set-SongEnd.ps1)."
}
Write-Host ("Lyric: {0} sung syllables, {1} instrumental break(s); at {2} syll/s that is about {3} s." -f $estimate.Syllables, $estimate.InstrumentalBreaks, $SyllablesPerSec, $estimate.Seconds)
foreach ($w in $captionWarnings) { Write-Host "Caption warning: $w" -ForegroundColor Yellow }
foreach ($w in $lyricWarnings) { Write-Host "Lyric warning: $w" -ForegroundColor Yellow }
if ($PlanOnly) {
    Write-Host "Plan: '$Title', $Bpm BPM, $keyscale, $timesig beats/bar, $Duration s ($durationSource), $Variations take(s)"
    Write-Host "Caption ($($tags.Length) chars): $tags"
    return
}

$ckptNode = Find-ComfyNode $template 'Checkpoint'
$ckpt = $template[$ckptNode]['inputs']['ckpt_name']
if ($ckpt -match '(?i)(^|[_\-.])xl([_\-.]|$)') { throw "Workflow uses '$ckpt', a 4B XL checkpoint that does not fit 8 GB. Use the 2B turbo checkpoint." }
$ckptPath = Join-Path (Get-ComfyModelsDir $config) "checkpoints\$ckpt"
if (-not (Test-Path -LiteralPath $ckptPath)) { throw "Checkpoint not found: $ckptPath" }

$stats = Assert-ComfyServer $ComfyUrl

# ------------------------------------------------------------------ seeds and folders
if ($Seed -ge 0) {
    $seeds = @(0..($Variations - 1) | ForEach-Object { $Seed + $_ })
}
else {
    $set = [System.Collections.Generic.HashSet[long]]::new()
    while ($set.Count -lt $Variations) { $null = $set.Add([System.Random]::Shared.NextInt64(0, 4294967296)) }
    $seeds = @($set)
}

$slug = ConvertTo-StudioSlug $Title
$date = Get-Date -Format 'yyyy-MM-dd'
$draftsRoot = Join-Path (Resolve-StudioPath $config.MediaRoot) 'Drafts'
$destDir = Join-Path $draftsRoot "$date-$slug"
$n = 2
while (Test-Path -LiteralPath $destDir) { $destDir = Join-Path $draftsRoot "$date-$slug-$n"; $n++ }
$runId = "$(Get-Date -Format 'yyyyMMdd-HHmmss')-$slug"

# ------------------------------------------------------------------ queue
$textNode = Find-ComfyNode $template 'Text Encode'
$latentNode = Find-ComfyNode $template 'Empty Latent'
$samplerNode = Find-ComfyNode $template 'Sampler'
$saveNode = Find-ComfyNode $template 'Save Draft'

Write-Host "Drafting '$Title': $Bpm BPM, $keyscale, $timesig beats/bar, $Duration s ($durationSource), $Variations take(s)"
Write-Host "Style: $tags"
Invoke-ComfyFree $ComfyUrl
$jobs = for ($i = 0; $i -lt $Variations; $i++) {
    $wf = Import-ComfyWorkflow $workflowPath
    $t = $wf[$textNode]['inputs']
    $t['tags'] = $tags; $t['lyrics'] = $lyrics; $t['seed'] = $seeds[$i]; $t['bpm'] = $Bpm
    $t['duration'] = $Duration; $t['timesignature'] = $timesig; $t['language'] = $language; $t['keyscale'] = $keyscale
    $wf[$latentNode]['inputs']['seconds'] = $Duration
    $wf[$samplerNode]['inputs']['seed'] = $seeds[$i]
    $wf[$saveNode]['inputs']['filename_prefix'] = "music-briar-brimstone/$runId/take{0:D2}" -f ($i + 1)
    [pscustomobject]@{ Take = $i + 1; Seed = $seeds[$i]; PromptId = (Submit-ComfyPrompt $ComfyUrl $wf) }
}

# ------------------------------------------------------------------ collect
New-Item -ItemType Directory -Force -Path $destDir | Out-Null
$takes = foreach ($job in $jobs) {
    $hist = Wait-ComfyPrompt -Url $ComfyUrl -PromptId $job.PromptId -TimeoutSec $TimeoutSec -Activity "Take $($job.Take)/$Variations"
    $files = @(Get-ComfyOutputFiles -History $hist -OutputDir $outputDir | Where-Object { Test-Path -LiteralPath $_.Path })
    # HighQualityAudioSaver reports success even when a write fails, so require the file itself.
    if ($files.Count -ne 1) { throw "Take $($job.Take): expected 1 WAV from ComfyUI, found $($files.Count). Check the ComfyUI log." }
    $info = Get-AudioStreamInfo $files[0].Path
    if ($info.Codec -ne 'pcm_f32le') { throw "Take $($job.Take): expected 32-bit float WAV, got $($info.Codec)." }
    $name = 'take_{0:D2}_seed{1}.wav' -f $job.Take, $job.Seed
    Copy-Item -LiteralPath $files[0].Path -Destination (Join-Path $destDir $name)
    Write-Host ("  take {0}: {1} ({2} Hz, {3} ch, {4} s)" -f $job.Take, $name, $info.SampleRate, $info.Channels, $info.Duration)
    [ordered]@{ take = $job.Take; seed = $job.Seed; file = $name; prompt_id = $job.PromptId
                sample_rate = $info.SampleRate; channels = $info.Channels; duration_sec = $info.Duration; format = 'WAV 32-bit float' }
}

$enc = $template[$textNode]['inputs']; $smp = $template[$samplerNode]['inputs']
$lyricsRef = if ($lyricsFile.StartsWith($repo, [System.StringComparison]::OrdinalIgnoreCase)) { $lyricsFile.Substring($repo.Length).TrimStart('\').Replace('\', '/') } else { $lyricsFile }
$meta = [ordered]@{
    title              = $Title
    slug               = $slug
    created            = (Get-Date).ToString('o')
    bpm                = $Bpm
    key                = $keyscale
    time_signature     = $TimeSignature.Trim()
    beats_per_bar      = "$timesig"
    duration_sec       = $Duration
    duration_source    = $durationSource
    lyric_syllables    = $estimate.Syllables
    syllables_per_sec  = $SyllablesPerSec
    duration_estimate_sec = $estimate.Seconds
    language           = "$language"
    preset             = if ($Preset) { $Preset } else { $null }
    persona            = if ($Persona) { $Persona } else { $null }
    style_input        = $Style
    style              = $tags
    dry_vocal_cue      = [bool]$DryVocalCue
    caption_warnings   = @($captionWarnings)
    lyric_warnings     = @($lyricWarnings)
    lyrics_path        = $lyricsRef
    lyrics             = $lyrics
    takes              = @($takes)
    generator          = [ordered]@{
        model = 'ACE-Step 1.5 (2B turbo)'; weights_license = 'Apache-2.0'
        workflow = 'Workflows/01_draft_acestep_api.json'; checkpoint = $ckpt
        shift = $template[(Find-ComfyNode $template 'Model Sampling')]['inputs']['shift']
        steps = $smp['steps']; cfg = $smp['cfg']; sampler = $smp['sampler_name']; scheduler = $smp['scheduler']
        cfg_scale = $enc['cfg_scale']; temperature = $enc['temperature']; top_p = $enc['top_p']; top_k = $enc['top_k']; min_p = $enc['min_p']
        comfyui_version = $stats.system.comfyui_version
    }
}
$metaPath = Join-Path $destDir 'draft_meta.json'
[System.IO.File]::WriteAllText($metaPath, ($meta | ConvertTo-Json -Depth 10) + "`n", [System.Text.UTF8Encoding]::new($false))

Write-Host ''
Write-Host "Drafts: $destDir" -ForegroundColor Green
Write-Host 'Pick the best take, then run Scripts/Export-SongStems.ps1 -InputWav <take>.'
