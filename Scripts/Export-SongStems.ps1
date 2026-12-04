#Requires -Version 7.0
<#
.SYNOPSIS
    Splits a chosen draft into stems and swaps the lead vocal with an RVC voice (Graph B).

.DESCRIPTION
    Uploads -InputWav to ComfyUI, runs Workflows\02_finish_stems_rvc_api.json, and moves the results to
    <ComfyExportsDir>\<YYYY-MM-DD-slug>\ as:
        01_vocals_rvc.wav   lead vocal converted with the RVC voice (absent with -SkipRvc)
        02_vocals_orig.wav  original lead vocal (Mel-Band RoFormer)
        03_drums.wav        \
        04_bass.wav          > Hybrid Demucs split of the instrumental
        05_other.wav        /
    All stems are 32-bit float WAV at 44.1 kHz (the separators' fixed rate, whatever the input rate;
    set your MorningDAW project to 44.1 kHz). A track_meta.json records BPM, key,
    time signature, the RVC settings and every stem.

    BPM, key and time signature are metadata only (Graph B does not use them); they are read from a
    draft_meta.json next to the input unless given.

.PARAMETER InputWav
    The winning draft (a WAV file).

.PARAMETER SongSlug
    Folder name for the export. Default: the draft's slug, or the input file name.

.PARAMETER VoiceModel
    RVC voice: 'local:<name>.pth' or a bare name for a model deployed with Deploy-VoiceModel.ps1, or any
    other voice ComfyUI lists (e.g. a TTS-Audio-Suite catalogue voice). Default: DefaultVoiceModel from
    studio.config.local.json. When neither is set, the RVC swap is skipped and the draft model's own vocal (YuE2) stays
    the lead: Briar & Brimstone's default until your own voice model is trained.

.PARAMETER PitchShift
    Semitones, -14 to 14 (default 0).

.PARAMETER IndexRatio
    How strongly the .index steers timbre, 0-1 (default 0.72).

.PARAMETER ConsonantProtection
    Protects breaths and consonants, 0-0.5 (default 0.30).

.PARAMETER VolumeEnvelope
    How much of the converted voice's own loudness envelope to use, 0-1 (default 0.25).

.PARAMETER SkipRvc
    Skip the voice swap even when a voice model is set; export the four other stems only.

.PARAMETER ComfyUrl
    ComfyUI URL. Default: ComfyUiUrl from studio.config.local.json.

.EXAMPLE
    pwsh -File Scripts/Export-SongStems.ps1 -InputWav workspace\Drafts\2026-12-01-pretty-polly\take_02_seed123.wav
    No voice model set: keeps the draft model's own vocal (YuE2) as the lead (02_vocals_orig).

.EXAMPLE
    pwsh -File Scripts/Export-SongStems.ps1 -InputWav workspace\Drafts\2026-12-01-pretty-polly\take_02_seed123.wav -VoiceModel myvoice
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$InputWav,
    [string]$SongSlug,
    [string]$VoiceModel,
    [ValidateRange(-14, 14)][int]$PitchShift = 0,
    [ValidateRange(0.0, 1.0)][double]$IndexRatio = 0.72,
    [ValidateRange(0.0, 0.5)][double]$ConsonantProtection = 0.30,
    [ValidateRange(0.0, 1.0)][double]$VolumeEnvelope = 0.25,
    [int]$Bpm,
    [string]$Key,
    [string]$TimeSignature,
    [switch]$SkipRvc,
    [string]$ComfyUrl,
    [int]$TimeoutSec = 3600
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'StudioCommon.psm1') -Force

$Stems = '01_vocals_rvc', '02_vocals_orig', '03_drums', '04_bass', '05_other'
# Both separators run at 44.1 kHz whatever the input rate: ComfyUI-MelBandRoFormer resamples to a fixed
# 44100 (nodes.py) and Hybrid Demucs uses HDEMUCS_HIGH_MUSDB_PLUS.sample_rate (44100). The RVC vocal is
# rendered at the same rate so all five stems line up sample for sample.
$StemSampleRate = 44100
$RvcNodeTitles = 'RVC Pitch Options', 'RVC Engine', 'RVC Voice Model', 'Voice Changer', 'Save 01_vocals_rvc'

$repo = Get-StudioRepoRoot
$config = Get-StudioConfig
if (-not $ComfyUrl) { $ComfyUrl = $config.ComfyUiUrl }

# Briar & Brimstone starts on the draft model's own vocals (YuE2): with no -VoiceModel and no DefaultVoiceModel in the
# config, the RVC swap is skipped. Set DefaultVoiceModel once your own voice is deployed.
if (-not $PSBoundParameters.ContainsKey('VoiceModel')) { $VoiceModel = Get-StudioConfigValue $config 'DefaultVoiceModel' }
if (-not $SkipRvc -and [string]::IsNullOrWhiteSpace($VoiceModel)) {
    Write-Host 'No voice model set (-VoiceModel or DefaultVoiceModel): keeping the draft model''s own vocal; RVC skipped.' -ForegroundColor Yellow
    $SkipRvc = [switch]$true
}
$outputDir = Resolve-StudioPath (Get-StudioConfigValue $config 'ComfyUiOutputDir')
if (-not $outputDir) { $outputDir = Join-Path (Resolve-StudioPath $config.ComfyUiRoot) 'output' }
$inputDir = Resolve-StudioPath (Get-StudioConfigValue $config 'ComfyUiInputDir')
if (-not $inputDir) { $inputDir = Join-Path (Resolve-StudioPath $config.ComfyUiRoot) 'input' }
$exportsRoot = Resolve-StudioPath $config.ComfyExportsDir
$rvcDir = Resolve-StudioPath (Get-StudioConfigValue $config 'RvcModelsDir')
$schemas = Get-Content -LiteralPath (Join-Path $repo 'Workflows\node_schemas.json') -Raw | ConvertFrom-Json -AsHashtable -Depth 100
$workflowPath = Join-Path $repo 'Workflows\02_finish_stems_rvc_api.json'

# ------------------------------------------------------------------ input and metadata
$source = Get-Item -LiteralPath (Resolve-StudioPath $InputWav)
if ($source.Extension -ine '.wav') { throw "InputWav must be a .wav file: $($source.FullName)" }
$srcInfo = Get-AudioStreamInfo $source.FullName

$draftMeta = $null
$metaFile = Join-Path $source.DirectoryName 'draft_meta.json'
if (Test-Path -LiteralPath $metaFile) { $draftMeta = Get-Content -LiteralPath $metaFile -Raw | ConvertFrom-Json }
if (-not $Bpm -and $draftMeta) { $Bpm = $draftMeta.bpm }
if (-not $Key -and $draftMeta) { $Key = $draftMeta.key }
if (-not $TimeSignature -and $draftMeta) { $TimeSignature = $draftMeta.time_signature }
$take = if ($draftMeta) { $draftMeta.takes | Where-Object { $_.file -eq $source.Name } | Select-Object -First 1 } else { $null }

# Duet and gang-vocal presets (multi_voice) hold several singers in one vocal stem: never RVC-convert them.
$presetName = if ($draftMeta -and $draftMeta.preset) { [string]$draftMeta.preset } else { $null }
$multiVoice = $false
if ($presetName) {
    $presetFile = Join-Path $repo 'Styles\genre_presets.json'
    $presetDoc = Get-Content -LiteralPath $presetFile -Raw | ConvertFrom-Json -AsHashtable -Depth 20
    if ($presetDoc.presets.ContainsKey($presetName)) { $multiVoice = [bool]$presetDoc.presets[$presetName].multi_voice }
}
if ($multiVoice -and -not $SkipRvc) {
    if ($PSBoundParameters.ContainsKey('VoiceModel')) {
        throw "Preset '$presetName' is multi_voice (several singers in one vocal stem), which is never RVC-converted. Leave -VoiceModel unset or pass -SkipRvc."
    }
    Write-Host "Preset '$presetName' is multi_voice: RVC skipped, the draft's own vocal stays." -ForegroundColor Yellow
    $SkipRvc = [switch]$true
}
if (-not $SongSlug) {
    $SongSlug = if ($draftMeta -and $draftMeta.slug) { $draftMeta.slug } else { $source.BaseName }
}
$SongSlug = ConvertTo-StudioSlug $SongSlug

$stats = Assert-ComfyServer $ComfyUrl

# ------------------------------------------------------------------ voice model
$voice = $null
if (-not $SkipRvc) {
    $outRates = Find-SchemaComboValues -Schemas $schemas -ClassType 'RVCEngineNode' -InputName 'output_sample_rate'
    $outRate = $outRates | Where-Object { "$_" -eq "$StemSampleRate" } | Select-Object -First 1
    if ($null -eq $outRate) { throw "The RVC engine cannot output $StemSampleRate Hz (options: $($outRates -join ', ')); node_schemas.json may be out of date." }

    $live = @((Invoke-RestMethod "$($ComfyUrl.TrimEnd('/'))/object_info/LoadRVCModelNode").LoadRVCModelNode.input.required.model[0])
    $candidates = @($VoiceModel)
    if ($VoiceModel -notlike 'local:*') {
        $bare = if ($VoiceModel -like '*.pth') { $VoiceModel } else { "$VoiceModel.pth" }
        $candidates = @("local:$bare", $VoiceModel, $bare)  # a deployed model wins over a catalogue name
    }
    $voice = $candidates | Where-Object { $live -contains $_ } | Select-Object -First 1
    if (-not $voice) {
        $locals = $live | Where-Object { $_ -like 'local:*' }
        throw ("Voice model '$VoiceModel' is not available in ComfyUI. Deployed: $(if ($locals) { $locals -join ', ' } else { 'none' }). " +
               "Deploy one with Scripts/Deploy-VoiceModel.ps1, pick another voice ComfyUI lists, or leave -VoiceModel unset to keep the draft model's own vocal.")
    }
    # 'local:' only means the file is on disk; a downloaded catalogue voice is local too. A voice counts
    # as deployed (yours) only if Deploy-VoiceModel.ps1 put it in RvcModelsDir.
    $voiceDeployed = [bool]($rvcDir -and $voice -like 'local:*' -and (Test-Path -LiteralPath (Join-Path $rvcDir ($voice -replace '^local:', ''))))
}

# ------------------------------------------------------------------ upload
$runId = "$(Get-Date -Format 'yyyyMMdd-HHmmss')-$SongSlug"
$uploadSub = "music-briar-brimstone/$runId"
try {
    $audioRef = Send-ComfyUpload -Url $ComfyUrl -Path $source.FullName -Subfolder $uploadSub
}
catch {
    Write-Host "Upload failed ($($_.Exception.Message)); copying into ComfyUI's input folder instead." -ForegroundColor Yellow
    $stage = Join-Path $inputDir $uploadSub
    New-Item -ItemType Directory -Force -Path $stage | Out-Null
    Copy-Item -LiteralPath $source.FullName -Destination $stage
    $audioRef = "$uploadSub/$($source.Name)"
}

# ------------------------------------------------------------------ workflow
$wf = Import-ComfyWorkflow $workflowPath
$wf[(Find-ComfyNode $wf 'Load Song')]['inputs']['audio'] = $audioRef
foreach ($stem in $Stems) {
    $id = Find-ComfyNode $wf "Save $stem"
    $wf[$id]['inputs']['filename_prefix'] = "music-briar-brimstone/$runId/$stem"
}
if ($SkipRvc) {
    foreach ($t in $RvcNodeTitles) { $wf.Remove((Find-ComfyNode $wf $t)) }
}
else {
    $e = $wf[(Find-ComfyNode $wf 'RVC Engine')]['inputs']
    $e['pitch'] = $PitchShift; $e['index_ratio'] = $IndexRatio; $e['consonant_protection'] = $ConsonantProtection
    $e['volume_envelope'] = $VolumeEnvelope; $e['output_sample_rate'] = $outRate
    $wf[(Find-ComfyNode $wf 'RVC Voice Model')]['inputs']['model'] = $voice
}
$expected = if ($SkipRvc) { $Stems | Select-Object -Skip 1 } else { $Stems }
$saveIds = @{}
foreach ($stem in $expected) { $saveIds[(Find-ComfyNode $wf "Save $stem")] = $stem }

Write-Host "Exporting stems for '$SongSlug' from $($source.Name) ($($srcInfo.SampleRate) Hz, $($srcInfo.Channels) ch, $($srcInfo.Duration) s)"
Write-Host $(if ($SkipRvc) { 'RVC: skipped' } else { "RVC: $voice, pitch $PitchShift, index $IndexRatio, protect $ConsonantProtection, envelope $VolumeEnvelope, rmvpe" })
Invoke-ComfyFree $ComfyUrl
$promptId = Submit-ComfyPrompt $ComfyUrl $wf
$hist = Wait-ComfyPrompt -Url $ComfyUrl -PromptId $promptId -TimeoutSec $TimeoutSec -Activity 'Graph B (stems + RVC)'

# ------------------------------------------------------------------ collect
$files = @(Get-ComfyOutputFiles -History $hist -OutputDir $outputDir)
$byStem = @{}
foreach ($f in $files) { if ($saveIds.ContainsKey($f.NodeId) -and (Test-Path -LiteralPath $f.Path)) { $byStem[$saveIds[$f.NodeId]] = $f.Path } }
# HighQualityAudioSaver reports success even when a write fails, so require every file.
$missing = @($expected | Where-Object { -not $byStem.ContainsKey($_) })
if ($missing.Count -gt 0) { throw "ComfyUI finished but these stems were not written: $($missing -join ', '). Check the ComfyUI log." }

$date = Get-Date -Format 'yyyy-MM-dd'
$destDir = Join-Path $exportsRoot "$date-$SongSlug"
$n = 2
while (Test-Path -LiteralPath $destDir) { $destDir = Join-Path $exportsRoot "$date-$SongSlug-$n"; $n++ }
New-Item -ItemType Directory -Force -Path $destDir | Out-Null

$stemMeta = [ordered]@{}
$warnings = [System.Collections.Generic.List[string]]::new()
foreach ($stem in $expected) {
    $dest = Join-Path $destDir "$stem.wav"
    Move-Item -LiteralPath $byStem[$stem] -Destination $dest
    $info = Get-AudioStreamInfo $dest
    if ($info.Codec -ne 'pcm_f32le') { $warnings.Add("$stem is $($info.Codec), expected 32-bit float") }
    if ($info.SampleRate -ne $StemSampleRate) { $warnings.Add("$stem is $($info.SampleRate) Hz; stems should be $StemSampleRate Hz") }
    if ([math]::Abs($info.Duration - $srcInfo.Duration) -gt 0.05) { $warnings.Add("$stem is $($info.Duration) s; the input is $($srcInfo.Duration) s") }
    $stemMeta[$stem] = [ordered]@{ file = "$stem.wav"; sample_rate = $info.SampleRate; channels = $info.Channels; duration_sec = $info.Duration; format = 'WAV 32-bit float' }
    Write-Host ("  {0,-16} {1} Hz, {2} ch, {3} s" -f "$stem.wav", $info.SampleRate, $info.Channels, $info.Duration)
}

# Tidy ComfyUI's folders: the now-empty output run folder and our uploaded copy of the input.
$runOut = Join-Path $outputDir "music-briar-brimstone\$runId"
if ((Test-Path -LiteralPath $runOut) -and -not (Get-ChildItem -LiteralPath $runOut -Force)) { Remove-Item -LiteralPath $runOut }
$uploaded = Join-Path $inputDir ($audioRef -replace '/', '\')
if (Test-Path -LiteralPath $uploaded) {
    Remove-Item -LiteralPath $uploaded
    $upDir = Split-Path -Parent $uploaded
    if (-not (Get-ChildItem -LiteralPath $upDir -Force)) { Remove-Item -LiteralPath $upDir }
}

$meta = [ordered]@{
    song_slug       = $SongSlug
    created         = (Get-Date).ToString('o')
    source_wav      = $source.FullName
    source_take     = if ($take) { [ordered]@{ take = $take.take; seed = $take.seed } } else { $null }
    preset          = $presetName
    multi_voice     = $multiVoice
    lead_vocal      = if ($SkipRvc) { 'AI-generated: the draft model''s own vocal, not the artist singing' } else { 'RVC-converted lead vocal' }
    generator       = if ($draftMeta -and $draftMeta.generator) { $draftMeta.generator } else { $null }
    bpm             = if ($Bpm) { $Bpm } else { $null }
    key             = if ($Key) { $Key } else { $null }
    time_signature  = if ($TimeSignature) { $TimeSignature } else { $null }
    sample_rate     = $StemSampleRate
    source_sample_rate = $srcInfo.SampleRate
    rvc             = if ($SkipRvc) { [ordered]@{ skipped = $true } } else {
                          [ordered]@{ skipped = $false; voice_model = $voice; voice_model_deployed = $voiceDeployed; pitch_shift = $PitchShift; index_ratio = $IndexRatio
                                      consonant_protection = $ConsonantProtection; volume_envelope = $VolumeEnvelope
                                      pitch_detection = 'rmvpe'; index_mode = 'auto'; output_sample_rate = $outRate } }
    separation      = [ordered]@{ vocals = 'Mel-Band RoFormer (MelBandRoformer_fp32)'; instrumental = 'Hybrid Demucs (AudioSeparation)' }
    stems           = $stemMeta
    warnings        = @($warnings)
    workflow        = 'Workflows/02_finish_stems_rvc_api.json'
    prompt_id       = $promptId
    comfyui_version = $stats.system.comfyui_version
}
[System.IO.File]::WriteAllText((Join-Path $destDir 'track_meta.json'), ($meta | ConvertTo-Json -Depth 10) + "`n", [System.Text.UTF8Encoding]::new($false))

Write-Host ''
foreach ($w in $warnings) { Write-Host "WARNING: $w" -ForegroundColor Yellow }
Write-Host "Stems: $destDir" -ForegroundColor Green
if ($draftMeta -and "$($draftMeta.generator.model)" -match 'YuE2') {
    # YuE2 takes end where the score ends: no tail to trim.
    Write-Host "Next: pwsh -File Scripts/Test-VocalLyrics.ps1 -ExportDir '$destDir' (lyric audit), then Scripts/Export-SongSheet.ps1 (chord chart and lead sheet)."
}
else {
    Write-Host "Next: pwsh -File Scripts/Set-SongEnd.ps1 -ExportDir '$destDir' (ends the song shortly after the last lyric)."
}
