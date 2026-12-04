#Requires -Version 7.0
<#
.SYNOPSIS
    Packages a MorningDAW master into a Symphonic Starter release bundle, mints an ISRC from your local
    ledger, writes ASCAP/MLC/SoundExchange + U.S. Copyright Office manifests, and optionally stages
    Faircamp and a 1080p YouTube visualizer (Stage 4).

.DESCRIPTION
    Validates a finished stereo WAV/FLAC master bounced from MorningDAW, checks loudness and true peak
    with ffmpeg (ebur128), and writes a clean release folder under <ReleasesDir>\<YYYY-MM-DD-slug>\:
      - <slug>_symphonic_master.wav   24-bit PCM WAV at native sample rate, all metadata stripped
      - cover_3000.jpg                3000x3000 RGB JPEG, metadata stripped (when -CoverImage is given)
      - symphonic_submission.md       copy-paste checklist for Symphonic Starter (copied to clipboard)
      - royalty_registrations.csv     one-row sheet for ASCAP, The MLC, and SoundExchange
      - human_authorship_proof.json   SHA-256 audit trail + U.S. Copyright Office hybrid claim wording
      - release_manifest.json         machine-readable release record

    When -StageFaircamp is passed (requires -CoverImage), also stages a tagged 24-bit FLAC, cover.jpg,
    and release.eno into <FaircampCatalogDir>\<YYYY-MM-DD-slug>\ (and creates catalog.eno if absent).
    When -RenderVisualizer is passed (requires -CoverImage), renders <slug>_youtube_1080p.mp4.

.PARAMETER MasterWav
    Finished stereo mix/master WAV or FLAC exported from MorningDAW.

.PARAMETER Title
    Release/track title. Default: read from linked draft_meta.json when available.

.PARAMETER ExportDir
    Stem export folder containing track_meta.json. Default: newest matching slug in ComfyExportsDir, if any.

.PARAMETER CoverImage
    Square (1:1, >= 1000x1000 px) PNG, JPG, or WebP cover image. Converted to 3000x3000 RGB JPEG.

.PARAMETER ReleaseDate
    Target store release date (YYYY-MM-DD). Default: 21 days from today (unlocks Spotify editorial pitching).

.PARAMETER LyricsSource
    'Original' (default): lyrics written by you. 'Traditional': a public-domain song (e.g. Pretty Polly);
    the authorship claim then excludes the words and melody and credits you as arranger only.

.EXAMPLE
    pwsh -File Scripts/New-ReleasePackage.ps1 -MasterWav workspace\MorningDAW_Projects\where-the-briar-grows.wav -Title 'Where the Briar Grows' -CoverImage workspace\Drafts\cover.png -Genre 'Country' -StageFaircamp -RenderVisualizer

.EXAMPLE
    pwsh -File Scripts/New-ReleasePackage.ps1 -MasterWav workspace\MorningDAW_Projects\pretty-polly.wav -Title 'Pretty Polly' -LyricsSource Traditional -Genre 'Folk'
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$MasterWav,
    [string]$Title,
    [string]$SongSlug,
    [string]$VersionTag = 'main',
    [string]$ExportDir,
    [string]$LyricsPath,
    [string]$CoverImage,
    [string]$PrimaryArtist,
    [string]$RecordLabel,
    [string]$Genre = 'Country',
    [ValidateSet('Original', 'Traditional')][string]$LyricsSource = 'Original',
    [string]$ReleaseDate = (Get-Date).AddDays(21).ToString('yyyy-MM-dd'),
    [switch]$Explicit,
    [ValidateSet('None', 'Assisted', 'Generated')][string]$ArtworkAiUsage = 'None',
    [string]$IsrcOverride,
    [switch]$MintNewIsrc,
    [string]$Upc,
    [string]$PurchaseUrl,
    [string]$ReleasesDir,
    [string]$FaircampCatalogDir,
    [switch]$StageFaircamp,
    [switch]$RenderVisualizer,
    [switch]$AllowHotTruePeak,
    [switch]$NoClipboard,
    [switch]$NoExplorer
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'StudioCommon.psm1') -Force
$inv = [System.Globalization.CultureInfo]::InvariantCulture

$repo = Get-StudioRepoRoot
$config = Get-StudioConfig
$mediaRoot = Resolve-StudioPath $config.MediaRoot
$releasesRoot = if ($ReleasesDir) { Resolve-StudioPath $ReleasesDir } else { Resolve-StudioPath (Get-StudioConfigValue $config 'ReleasesDir') }
if (-not $releasesRoot) { $releasesRoot = Join-Path $mediaRoot 'Releases' }
$exportsRoot = Resolve-StudioPath (Get-StudioConfigValue $config 'ComfyExportsDir')

if (-not $PrimaryArtist) { $PrimaryArtist = Get-StudioConfigValue $config 'ArtistName' }
if ([string]::IsNullOrWhiteSpace($PrimaryArtist)) { $PrimaryArtist = 'Briar & Brimstone' }
if (-not $RecordLabel) { $RecordLabel = Get-StudioConfigValue $config 'RecordLabel' }
if ([string]::IsNullOrWhiteSpace($RecordLabel)) { $RecordLabel = 'Clever Misfits' }

if ($ReleaseDate -notmatch '^\d{4}-\d{2}-\d{2}$') {
    throw "ReleaseDate must be YYYY-MM-DD, got '$ReleaseDate'."
}
if (($StageFaircamp -or $RenderVisualizer) -and -not $CoverImage) {
    throw '-StageFaircamp and -RenderVisualizer require -CoverImage so the storefront and video have artwork.'
}

# ------------------------------------------------------------------ validate master audio
$masterFile = Get-Item -LiteralPath (Resolve-StudioPath $MasterWav)
if ($masterFile.Extension -notin '.wav', '.flac') {
    throw "MasterWav must be a lossless .wav or .flac file: $($masterFile.FullName)"
}
$masterInfo = Get-AudioStreamInfo $masterFile.FullName
$allowedRates = @(44100, 48000, 88200, 96000, 176400, 192000)
if ($masterInfo.Channels -ne 2) {
    throw "Symphonic requires a 2-channel stereo master; $($masterFile.Name) has $($masterInfo.Channels) channel(s)."
}
if ($masterInfo.SampleRate -notin $allowedRates) {
    throw "Sample rate $($masterInfo.SampleRate) Hz is not accepted by Symphonic ($($allowedRates -join ', ') Hz)."
}
if ($masterInfo.Duration -lt 30.0) {
    Write-Warning "Track duration is $($masterInfo.Duration) s (< 30 s). Streaming platforms may demonetize or reject short tracks."
}

# ------------------------------------------------------------------ link stem & draft metadata
$trackMeta = $null
$trackMetaPath = $null
$draftMeta = $null
$draftMetaPath = $null

if ($ExportDir) {
    $resolvedExport = (Resolve-Path -LiteralPath (Resolve-StudioPath $ExportDir)).Path
    $candidate = Join-Path $resolvedExport 'track_meta.json'
    if (-not (Test-Path -LiteralPath $candidate)) { throw "No track_meta.json found in $resolvedExport." }
    $trackMetaPath = $candidate
}
elseif ($exportsRoot -and (Test-Path -LiteralPath $exportsRoot)) {
    $guessSlug = if ($SongSlug) { ConvertTo-StudioSlug $SongSlug }
                 elseif ($Title) { ConvertTo-StudioSlug $Title }
                 else { ConvertTo-StudioSlug ($masterFile.BaseName -replace '[-_ ]*(master|mix|final|v\d+)$', '') }
    $match = Get-ChildItem -LiteralPath $exportsRoot -Directory |
        Where-Object { $_.Name -match "(^|\d{4}-\d{2}-\d{2}-)$([regex]::Escape($guessSlug))(-\d+)?$" -and
                       (Test-Path -LiteralPath (Join-Path $_.FullName 'track_meta.json')) } |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($match) { $trackMetaPath = Join-Path $match.FullName 'track_meta.json' }
}

if ($trackMetaPath) {
    $trackMeta = Get-Content -LiteralPath $trackMetaPath -Raw | ConvertFrom-Json
    if ($trackMeta.source_wav) {
        $dmCandidate = Join-Path (Split-Path -Parent "$($trackMeta.source_wav)") 'draft_meta.json'
        if (Test-Path -LiteralPath $dmCandidate) {
            $draftMetaPath = $dmCandidate
            $draftMeta = Get-Content -LiteralPath $dmCandidate -Raw | ConvertFrom-Json
        }
    }
}

if (-not $Title) {
    if ($draftMeta -and $draftMeta.title) { $Title = "$($draftMeta.title)" }
    elseif ($trackMeta -and $trackMeta.song_slug) { $Title = "$($trackMeta.song_slug)" }
    else { throw 'Pass -Title (no linked draft_meta.json was found to read the song title from).' }
}
if (-not $SongSlug) {
    $SongSlug = if ($trackMeta -and $trackMeta.song_slug) { "$($trackMeta.song_slug)" } else { $Title }
}
$SongSlug = ConvertTo-StudioSlug $SongSlug
$versionSlug = ConvertTo-StudioSlug $VersionTag

# Resolve lyrics text if available
$lyricsText = ''
$resolvedLyricsFile = $null
if ($LyricsPath) {
    $resolvedLyricsFile = (Resolve-Path -LiteralPath (Resolve-StudioPath $LyricsPath)).Path
    $lyricsText = (Get-Content -LiteralPath $resolvedLyricsFile -Raw).Trim()
}
elseif ($draftMeta -and $draftMeta.lyrics_path) {
    $cand = Resolve-StudioPath "$($draftMeta.lyrics_path)"
    if ($cand -and (Test-Path -LiteralPath $cand)) {
        $resolvedLyricsFile = (Resolve-Path -LiteralPath $cand).Path
        $lyricsText = (Get-Content -LiteralPath $resolvedLyricsFile -Raw).Trim()
    }
    elseif ($draftMeta.lyrics) {
        $lyricsText = "$($draftMeta.lyrics)".Trim()
    }
}
else {
    $bySlug = Join-Path $repo "Lyrics\$(($SongSlug -replace '-', '_')).txt"
    if (Test-Path -LiteralPath $bySlug) {
        $resolvedLyricsFile = $bySlug
        $lyricsText = (Get-Content -LiteralPath $bySlug -Raw).Trim()
    }
}

# ------------------------------------------------------------------ loudness & true-peak QC (ebur128)
Write-Host "Measuring loudness & true peak of $($masterFile.Name)..."
$eburOut = & ffmpeg -nostats -hide_banner -nostdin -i $masterFile.FullName -af 'ebur128=peak=true' -f null - 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) { throw "ffmpeg ebur128 analysis failed on $($masterFile.FullName)." }

$lufsMatches = [regex]::Matches($eburOut, 'I:[ \t]+(-?[0-9.]+)\s*LUFS')
$lraMatches  = [regex]::Matches($eburOut, 'LRA:[ \t]+(-?[0-9.]+)\s*LU')
$tpMatches   = [regex]::Matches($eburOut, 'Peak:[ \t]+(-?[0-9.]+)\s*dBFS')
if ($lufsMatches.Count -eq 0 -or $tpMatches.Count -eq 0) {
    throw "Could not parse Integrated LUFS / True Peak from ffmpeg ebur128 output.`n$eburOut"
}
$integratedLufs = [double]::Parse($lufsMatches[$lufsMatches.Count - 1].Groups[1].Value, $inv)
$loudnessRange  = if ($lraMatches.Count -gt 0) { [double]::Parse($lraMatches[$lraMatches.Count - 1].Groups[1].Value, $inv) } else { 0.0 }
$truePeakDbtp   = [double]::Parse($tpMatches[$tpMatches.Count - 1].Groups[1].Value, $inv)

$qcWarnings = [System.Collections.Generic.List[string]]::new()
if ($truePeakDbtp -gt -0.9) {
    $msg = ("True peak is {0} dBTP (target <= -1.0 dBTP for Symphonic/DSP transcoding)." -f $truePeakDbtp.ToString('0.00', $inv))
    if (-not $AllowHotTruePeak) {
        throw "$msg Lower MorningDAW's Master Limiter ceiling to -1.0 dBTP and re-bounce, or pass -AllowHotTruePeak to override."
    }
    $qcWarnings.Add($msg)
    if ($truePeakDbtp -gt 0.0) {
        $qcWarnings.Add('True peak exceeds 0.0 dBFS: converting to 24-bit integer WAV will clip samples above full scale.')
    }
}
if ($integratedLufs -lt -16.5 -or $integratedLufs -gt -8.0) {
    $qcWarnings.Add(("Integrated loudness is {0} LUFS (Symphonic streaming target is roughly -12 to -14 LUFS)." -f $integratedLufs.ToString('0.0', $inv)))
}

# ------------------------------------------------------------------ prepare output folder & ISRC
New-Item -ItemType Directory -Force -Path $releasesRoot | Out-Null
# Every project minting under the same IsrcRegistrantCode must share ONE ledger, or two projects can mint
# the same ISRC. Point IsrcLedgerPath at a shared file (e.g. outside both repos) when you run more than one.
$ledgerPath = Resolve-StudioPath (Get-StudioConfigValue $config 'IsrcLedgerPath')
# All Clever Misfits projects mint under one registrant code, so this repo never falls back to a ledger
# of its own: a second ledger could mint an ISRC another project already used.
$ledgerConfigured = [bool]$ledgerPath
if (-not $ledgerPath) { $ledgerPath = Join-Path $releasesRoot 'isrc_ledger.json' }
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $ledgerPath) | Out-Null
$isrcHyphen = 'PENDING-USISRC'
$isrcCompact = 'PENDING-USISRC'

$countryCode = Get-StudioConfigValue $config 'IsrcCountryCode'
if ([string]::IsNullOrWhiteSpace($countryCode)) { $countryCode = 'US' }
$countryCode = $countryCode.Trim().ToUpperInvariant()
$regCode = Get-StudioConfigValue $config 'IsrcRegistrantCode'
if ($regCode -and $regCode -notmatch '^<.*>$') { $regCode = $regCode.Trim().ToUpperInvariant() } else { $regCode = '' }

$ledger = if (Test-Path -LiteralPath $ledgerPath) {
    Get-Content -LiteralPath $ledgerPath -Raw | ConvertFrom-Json -AsHashtable -Depth 10
} else {
    [ordered]@{ schema_version = 1; entries = @() }
}
$entries = [System.Collections.Generic.List[object]]::new()
foreach ($e in @($ledger['entries'])) { if ($e) { $entries.Add($e) } }

if ($IsrcOverride) {
    $clean = ($IsrcOverride -replace '-', '').Trim().ToUpperInvariant()
    if ($clean -notmatch '^[A-Z]{2}[A-Z0-9]{3}\d{7}$') {
        throw "IsrcOverride '$IsrcOverride' is not a valid 12-character ISRC (CC-XXX-YY-NNNNN)."
    }
    $isrcCompact = $clean
    $isrcHyphen = '{0}-{1}-{2}-{3}' -f $clean.Substring(0, 2), $clean.Substring(2, 3), $clean.Substring(5, 2), $clean.Substring(7, 5)
}
elseif ($regCode) {
    if (-not $ledgerConfigured) {
        throw ("IsrcRegistrantCode is set but IsrcLedgerPath is empty. All Clever Misfits projects share one ISRC ledger; " +
               "set IsrcLedgerPath in studio.config.local.json to that shared file (the same path in every project), " +
               "or pass -IsrcOverride. This repo will not start a ledger of its own.")
    }
    if ($countryCode -notmatch '^[A-Z]{2}$') { throw "IsrcCountryCode must be 2 letters (e.g. 'US'), got '$countryCode'." }
    if ($regCode -notmatch '^[A-Z0-9]{3}$') { throw "IsrcRegistrantCode must be 3 letters/digits from usisrc.org, got '$regCode'." }

    $existing = if (-not $MintNewIsrc) {
        $entries | Where-Object { $_['song_slug'] -eq $SongSlug -and $_['version_tag'] -eq $versionSlug } | Select-Object -Last 1
    } else { $null }

    if ($existing) {
        $isrcHyphen = "$($existing['isrc'])"
        $isrcCompact = "$($existing['isrc_compact'])"
    }
    else {
        $yy = (Get-Date).ToString('yy', $inv)
        $prefix = "$countryCode$regCode$yy"
        $maxNum = 0
        foreach ($e in $entries) {
            $c = "$($e['isrc_compact'])"
            if ($c.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase)) {
                $n = [int]::Parse($c.Substring(7, 5), $inv)
                if ($n -gt $maxNum) { $maxNum = $n }
            }
        }
        $nextNum = $maxNum + 1
        if ($nextNum -gt 99999) { throw "ISRC designation limit (99999) reached for year $yy." }
        $desig = $nextNum.ToString('D5', $inv)
        $isrcHyphen = "$countryCode-$regCode-$yy-$desig"
        $isrcCompact = "$prefix$desig"
        $entries.Add([ordered]@{
            isrc         = $isrcHyphen
            isrc_compact = $isrcCompact
            song_slug    = $SongSlug
            version_tag  = $versionSlug
            title        = $Title
            artist       = $PrimaryArtist
            minted_at    = (Get-Date).ToString('o')
        })
        $ledger['entries'] = @($entries)
        [System.IO.File]::WriteAllText($ledgerPath, ($ledger | ConvertTo-Json -Depth 10) + "`n", [System.Text.UTF8Encoding]::new($false))
    }
}
else {
    $qcWarnings.Add('IsrcRegistrantCode is not set in studio.config.local.json. Register at usisrc.org ($95 one-time) before final DSP upload.')
}

$pkgDate = Get-Date -Format 'yyyy-MM-dd'
$folderSuffix = if ($versionSlug -eq 'main') { $SongSlug } else { "$SongSlug-$versionSlug" }
$pkgDir = Join-Path $releasesRoot "$pkgDate-$folderSuffix"
$seq = 2
while (Test-Path -LiteralPath $pkgDir) { $pkgDir = Join-Path $releasesRoot "$pkgDate-$folderSuffix-$seq"; $seq++ }
New-Item -ItemType Directory -Force -Path $pkgDir | Out-Null

# ------------------------------------------------------------------ write Symphonic 24-bit metadata-stripped WAV
$symphonicWavName = "${folderSuffix}_symphonic_master.wav"
$symphonicWavPath = Join-Path $pkgDir $symphonicWavName
Write-Host "Writing 24-bit metadata-stripped WAV -> $symphonicWavName ($($masterInfo.SampleRate) Hz)..."
Invoke-NativeCommand -FilePath 'ffmpeg' -ArgumentList @(
    '-y', '-hide_banner', '-nostdin',
    '-i', $masterFile.FullName,
    '-map', '0:a:0',
    '-map_metadata', '-1',
    '-fflags', '+bitexact',
    '-c:a', 'pcm_s24le',
    $symphonicWavPath
)
if (-not (Test-Path -LiteralPath $symphonicWavPath)) { throw "Failed to write $symphonicWavPath." }
$outWavInfo = Get-AudioStreamInfo $symphonicWavPath
if ($outWavInfo.Codec -ne 'pcm_s24le' -or $outWavInfo.SampleRate -ne $masterInfo.SampleRate -or $outWavInfo.Channels -ne 2) {
    throw "Output WAV verification failed: got $($outWavInfo.Codec), $($outWavInfo.SampleRate) Hz, $($outWavInfo.Channels) ch."
}

# ------------------------------------------------------------------ validate & convert cover art (3000x3000 RGB JPEG)
$coverOutPath = $null
if ($CoverImage) {
    $coverSrc = Get-Item -LiteralPath (Resolve-StudioPath $CoverImage)
    $probeJson = & ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of json $coverSrc.FullName | Out-String
    if ($LASTEXITCODE -ne 0) { throw "ffprobe could not read cover image: $($coverSrc.FullName)" }
    $imgStream = ($probeJson | ConvertFrom-Json).streams[0]
    $w = [int]$imgStream.width; $h = [int]$imgStream.height
    if ($w -ne $h) {
        throw "Cover image must be 1:1 square; $($coverSrc.Name) is ${w}x${h}."
    }
    if ($w -lt 1000) {
        throw "Cover image must be at least 1000x1000 px (3000x3000 recommended); $($coverSrc.Name) is ${w}x${h}."
    }
    if ($w -lt 3000) {
        $qcWarnings.Add("Cover source is ${w}x${h} px; upscaled to 3000x3000 JPEG. Generate/export at >= 3000x3000 px for sharper detail.")
    }
    $coverOutPath = Join-Path $pkgDir 'cover_3000.jpg'
    Invoke-NativeCommand -FilePath 'ffmpeg' -ArgumentList @(
        '-y', '-hide_banner', '-nostdin',
        '-i', $coverSrc.FullName,
        '-frames:v', '1',
        '-vf', 'scale=3000:3000:flags=lanczos,format=yuvj444p',
        '-q:v', '2',
        '-map_metadata', '-1',
        $coverOutPath
    )
    $coverMb = (Get-Item -LiteralPath $coverOutPath).Length / 1MB
    if ($coverMb -ge 50.0) { throw ("cover_3000.jpg is {0:N1} MB; Symphonic max is 50 MB." -f $coverMb) }
}

# ------------------------------------------------------------------ human authorship proof + manifests
if ($lyricsText) {
    [System.IO.File]::WriteAllText((Join-Path $pkgDir 'lyrics.txt'), $lyricsText + "`n", [System.Text.UTF8Encoding]::new($false))
}

$voiceModel = if ($trackMeta -and $trackMeta.rvc -and -not $trackMeta.rvc.skipped) { "$($trackMeta.rvc.voice_model)" } else { 'none (no RVC swap)' }
$voiceOwn   = [bool]($trackMeta -and $trackMeta.rvc -and $trackMeta.rvc.voice_model_deployed)
if ($trackMeta -and $trackMeta.rvc -and -not $trackMeta.rvc.skipped -and -not $voiceOwn) {
    $qcWarnings.Add("RVC voice '$voiceModel' is a placeholder/catalogue model, not a voice deployed with Deploy-VoiceModel.ps1. Verify commercial voice rights before releasing.")
}

$hashes = [ordered]@{
    source_master_sha256    = (Get-FileHash -LiteralPath $masterFile.FullName -Algorithm SHA256).Hash
    symphonic_master_sha256 = (Get-FileHash -LiteralPath $symphonicWavPath -Algorithm SHA256).Hash
}
if ($coverOutPath)      { $hashes['cover_3000_jpg_sha256'] = (Get-FileHash -LiteralPath $coverOutPath -Algorithm SHA256).Hash }
if ($resolvedLyricsFile){ $hashes['lyrics_sha256']         = (Get-FileHash -LiteralPath $resolvedLyricsFile -Algorithm SHA256).Hash }
if ($draftMetaPath)     { $hashes['draft_meta_sha256']     = (Get-FileHash -LiteralPath $draftMetaPath -Algorithm SHA256).Hash }
if ($trackMetaPath)     { $hashes['track_meta_sha256']     = (Get-FileHash -LiteralPath $trackMetaPath -Algorithm SHA256).Hash }

# Provenance wording follows what was actually used: whose voice the lead is, and whose words.
$rvcSkipped = -not ($trackMeta -and $trackMeta.rvc -and -not $trackMeta.rvc.skipped)
$vocalSource = if ($voiceOwn) { 'own' } elseif ($rvcSkipped) { 'synthetic' } else { 'third-party' }
$traditional = $LyricsSource -eq 'Traditional'
# The drafting model and its weights licence, as Export-SongStems.ps1 copied them from draft_meta.json.
$generator = if ($trackMeta -and $trackMeta.generator) { $trackMeta.generator }
             elseif ($draftMeta -and $draftMeta.generator) { $draftMeta.generator } else { $null }
$draftModel = if ($generator -and $generator.model) { "$($generator.model)" } else { 'ACE-Step 1.5 (2B turbo)' }
$draftLicense = if ($generator -and $generator.weights_license) { "$($generator.weights_license)" } else { 'Apache-2.0' }
if ($draftLicense -match '^(CC [A-Z-]+ \d\.\d)') { $draftLicense = $Matches[1] }
$authored = @()
if (-not $traditional) { $authored += 'Lyrics/words' }
if ($vocalSource -eq 'own') { $authored += 'vocal timbre source dataset (own recorded voice)' }
$authored += 'MIDI conversion, musical arrangement, stem editing, mixing, and mastering in MorningDAW'
$excluded = @('Pre-arrangement synthetic draft audio segments generated locally via open-source ACE-Step 1.5 (Apache-2.0)')
if ($vocalSource -eq 'synthetic') { $excluded += 'the lead vocal performance, which is the synthetic ACE-Step 1.5 voice (not the artist''s own)' }
if ($vocalSource -eq 'third-party') { $excluded += "the vocal timbre of the third-party RVC voice model '$voiceModel'" }
if ($traditional) { $excluded += 'the traditional public-domain words and melody' }
$vocalNote = switch ($vocalSource) {
    'own'         { 'custom RVC model trained on the artist''s own recorded vocals' }
    'synthetic'   { 'lead vocal generated by ACE-Step 1.5 (synthetic voice, not the artist''s own)' }
    'third-party' { "lead vocal converted with third-party RVC voice model '$voiceModel'" }
}
$lyricsNote = if ($traditional) { 'Traditional public-domain lyrics' } else { 'Human-written lyrics' }
if ($vocalSource -ne 'own') {
    $qcWarnings.Add("The lead vocal is not the artist's own voice ($vocalNote). Disclose it as AI-generated vocal where the distributor or platform asks, and do not describe it as the artist singing.")
}
if ($traditional) {
    $qcWarnings.Add('Traditional lyrics: register only your arrangement with your PRO and do not claim the words or melody as your own composition.')
}

$uscoClaim = [ordered]@{
    work_type           = 'Sound Recording and Musical Work (Hybrid Human + AI-Assisted)'
    author_created      = ($authored -join '; ') + '.'
    material_excluded   = ($excluded -join '; ') + '.'
    symphonic_ai_note   = "$lyricsNote, $vocalNote, and human MIDI conversion, arrangement, and mixing in MorningDAW; initial draft generated locally by open-source ACE-Step 1.5 (Apache-2.0)."
}

$proof = [ordered]@{
    generated_at    = (Get-Date).ToString('o')
    title           = $Title
    song_slug       = $SongSlug
    version_tag     = $versionSlug
    primary_artist  = $PrimaryArtist
    record_label    = $RecordLabel
    isrc            = $isrcHyphen
    isrc_compact    = $isrcCompact
    upc             = if ($Upc) { $Upc } else { 'ASSIGNED_BY_DISTRIBUTOR' }
    provenance      = [ordered]@{
        lyrics_human_authored = [bool]$lyricsText -and -not $traditional
        lyrics_source         = $LyricsSource
        lead_vocal_source     = $vocalSource
        draft_generator       = 'ACE-Step 1.5 (2B, local ComfyUI, Apache-2.0 license)'
        stem_separation       = 'Mel-Band RoFormer + Hybrid Demucs (local ComfyUI)'
        rvc_voice_model       = $voiceModel
        rvc_own_deployed_voice= $voiceOwn
        daw_arrangement       = 'MorningDAW (grid lock, Rhythm-to-MIDI, Melody-to-MIDI, hybrid mix chain)'
        artwork_ai_usage      = $ArtworkAiUsage
    }
    copyright_office = $uscoClaim
    sha256_hashes    = $hashes
}
[System.IO.File]::WriteAllText((Join-Path $pkgDir 'human_authorship_proof.json'), ($proof | ConvertTo-Json -Depth 10) + "`n", [System.Text.UTF8Encoding]::new($false))

# Royalty registrations CSV (ASCAP, The MLC, SoundExchange)
$writerName    = Get-StudioConfigValue $config 'WriterLegalName'
$writerIpi     = Get-StudioConfigValue $config 'WriterIpi'
$publisherName = Get-StudioConfigValue $config 'PublisherName'
$publisherIpi  = Get-StudioConfigValue $config 'PublisherIpi'
$durSecInt     = [int][math]::Round($outWavInfo.Duration)
$durMmSs       = '{0:D2}:{1:D2}' -f [int][math]::Floor($durSecInt / 60), ($durSecInt % 60)

$csvRow = [pscustomobject]@{
    Title              = $Title
    Version            = if ($versionSlug -eq 'main') { '' } else { $VersionTag }
    PrimaryArtist      = $PrimaryArtist
    RecordLabel        = $RecordLabel
    ISRC               = $isrcCompact
    ISRC_Hyphenated    = $isrcHyphen
    UPC                = if ($Upc) { $Upc } else { '' }
    ReleaseDate        = $ReleaseDate
    Duration_MMSS      = $durMmSs
    Duration_Sec       = $outWavInfo.Duration
    WriterLegalName    = if ($writerName) { $writerName } else { 'SET_IN_STUDIO_CONFIG' }
    WriterRole         = if ($traditional) { 'Arranger (AR) of a public-domain work (Traditional)' } else { 'Author/Composer (CA)' }
    WriterSharePct     = 100
    WriterIPI          = if ($writerIpi) { $writerIpi } else { 'SET_IN_STUDIO_CONFIG' }
    PublisherName      = if ($publisherName) { $publisherName } else { 'SET_IN_STUDIO_CONFIG' }
    PublisherSharePct  = 100
    PublisherIPI       = if ($publisherIpi) { $publisherIpi } else { 'SET_IN_STUDIO_CONFIG' }
}
$csvPath = Join-Path $pkgDir 'royalty_registrations.csv'
$csvRow | Export-Csv -LiteralPath $csvPath -NoTypeInformation -Encoding utf8

# Release manifest JSON
$bpmVal = if ($trackMeta -and $trackMeta.bpm) { $trackMeta.bpm } elseif ($draftMeta -and $draftMeta.bpm) { $draftMeta.bpm } else { $null }
$keyVal = if ($trackMeta -and $trackMeta.key) { "$($trackMeta.key)" } elseif ($draftMeta -and $draftMeta.key) { "$($draftMeta.key)" } else { '' }
$tsVal  = if ($trackMeta -and $trackMeta.time_signature) { "$($trackMeta.time_signature)" } elseif ($draftMeta -and $draftMeta.time_signature) { "$($draftMeta.time_signature)" } else { '' }

$manifest = [ordered]@{
    title            = $Title
    song_slug        = $SongSlug
    version_tag      = $versionSlug
    primary_artist   = $PrimaryArtist
    record_label     = $RecordLabel
    genre            = $Genre
    release_date     = $ReleaseDate
    explicit         = [bool]$Explicit
    isrc             = $isrcHyphen
    isrc_compact     = $isrcCompact
    upc              = if ($Upc) { $Upc } else { '' }
    purchase_url     = if ($PurchaseUrl) { $PurchaseUrl } else { '' }
    bpm              = $bpmVal
    key              = $keyVal
    time_signature   = $tsVal
    audio            = [ordered]@{
        file            = $symphonicWavName
        sample_rate     = $outWavInfo.SampleRate
        bit_depth       = 24
        channels        = 2
        duration_sec    = $outWavInfo.Duration
        integrated_lufs = [math]::Round($integratedLufs, 2)
        loudness_range  = [math]::Round($loudnessRange, 2)
        true_peak_dbtp  = [math]::Round($truePeakDbtp, 2)
    }
    cover_file       = if ($coverOutPath) { 'cover_3000.jpg' } else { '' }
    artwork_ai_usage = $ArtworkAiUsage
    warnings         = @($qcWarnings)
}
[System.IO.File]::WriteAllText((Join-Path $pkgDir 'release_manifest.json'), ($manifest | ConvertTo-Json -Depth 10) + "`n", [System.Text.UTF8Encoding]::new($false))

# Symphonic Starter submission checklist Markdown
$artTag = switch ($ArtworkAiUsage) { 'None' { 'None (Human-created)' }; 'Assisted' { 'Some / AI-Assisted' }; 'Generated' { 'All / AI-Generated' } }
$lyricsBlock = if ($lyricsText) { "``````text`n$lyricsText`n``````" } else { '_(No lyrics file linked — instrumental or paste manually)_' }
$submissionMd = @"
# Symphonic Starter Submission Sheet — $Title

## 1. Files to Upload
- **Audio Master:** ``$symphonicWavName`` ($($outWavInfo.SampleRate) Hz, 24-bit stereo WAV, metadata stripped, $($integratedLufs.ToString('0.0', $inv)) LUFS, $($truePeakDbtp.ToString('0.00', $inv)) dBTP)
- **Cover Art:** $(if ($coverOutPath) { '``cover_3000.jpg`` (3000x3000 RGB JPEG, metadata stripped)' } else { '_(Pass -CoverImage to generate cover_3000.jpg)_' })

## 2. Release & Track Metadata
| Field | Value |
|---|---|
| **Release / Track Title** | $Title |
| **Version** | $(if ($versionSlug -eq 'main') { '_(leave blank)_' } else { $VersionTag }) |
| **Primary Artist** | $PrimaryArtist |
| **Record Label** | $RecordLabel |
| **Primary Genre** | $Genre |
| **Release Date** | $ReleaseDate |
| **Explicit Lyrics** | $(if ($Explicit) { 'Yes (Explicit)' } else { 'No (Clean)' }) |
| **Track ISRC (12-char)** | ``$isrcCompact`` _(hyphenated: ``$isrcHyphen`` — paste your own, do NOT auto-generate)_ |
| **Release UPC** | $(if ($Upc) { "``$Upc``" } else { '_(Let Symphonic assign free release UPC, or supply GS1 GTIN)_' }) |
| **BPM / Key / Time Sig** | $(if ($bpmVal) { "$bpmVal BPM" } else { 'n/a' }) / $(if ($keyVal) { $keyVal } else { 'n/a' }) / $(if ($tsVal) { $tsVal } else { 'n/a' }) |
| **Songwriter (Legal Name)** | $(if ($traditional) { 'Traditional (public domain); arranged by ' } else { '' })$(if ($writerName) { $writerName } else { '_(your legal name)_' }) $(if ($traditional) { '(Arranger)' } else { '(100% Author & Composer)' }) |
| **Publisher** | $(if ($publisherName) { $publisherName } else { '_(self-published via ASCAP)_' }) |

## 3. Mandatory AI & Rights Checkboxes
- **Audio AI Disclosure:** **AI-Assisted**
  - *Tool / Provenance Note:* $($uscoClaim.symphonic_ai_note)
- **Artwork AI Disclosure:** **$artTag**
- **YouTube Content ID / UGC Monetization:** **LEAVE UNCHECKED (OFF)** — never submit hybrid AI-assisted audio to Content ID fingerprinting.
- **Publishing Administration Upsells:** **DECLINE** — register directly using ``royalty_registrations.csv`` at ASCAP, The MLC, and SoundExchange.

## 4. Lyrics
$lyricsBlock
"@
$subPath = Join-Path $pkgDir 'symphonic_submission.md'
[System.IO.File]::WriteAllText($subPath, $submissionMd.Trim() + "`n", [System.Text.UTF8Encoding]::new($false))

# ------------------------------------------------------------------ optional: stage Faircamp release
$faircampStageDir = $null
if ($StageFaircamp) {
    $fcCatalog = if ($FaircampCatalogDir) { Resolve-StudioPath $FaircampCatalogDir } else { Resolve-StudioPath (Get-StudioConfigValue $config 'FaircampCatalogDir') }
    if (-not $fcCatalog) { $fcCatalog = Join-Path $mediaRoot 'FaircampCatalog' }
    New-Item -ItemType Directory -Force -Path $fcCatalog | Out-Null

    $siteUrl = Get-StudioConfigValue $config 'FaircampSiteUrl'
    if ([string]::IsNullOrWhiteSpace($siteUrl)) { $siteUrl = 'https://clevermisfits.com/briar-brimstone/' }
    if (-not $siteUrl.EndsWith('/')) { $siteUrl += '/' }

    $catalogEnoPath = Join-Path $fcCatalog 'catalog.eno'
    if (-not (Test-Path -LiteralPath $catalogEnoPath)) {
        $catEno = @"
> Faircamp root catalog manifest for $PrimaryArtist
> Edit synopsis, theme, and social links freely. Comments in Eno start with '>'.

title: $PrimaryArtist
base_url: $siteUrl

-- synopsis
Official direct-to-fan catalog for $PrimaryArtist. Stream in full quality or download directly.
-- synopsis
"@
        [System.IO.File]::WriteAllText($catalogEnoPath, $catEno.Trim() + "`n", [System.Text.UTF8Encoding]::new($false))
    }

    $faircampStageDir = Join-Path $fcCatalog "$ReleaseDate-$folderSuffix"
    New-Item -ItemType Directory -Force -Path $faircampStageDir | Out-Null
    Copy-Item -LiteralPath $coverOutPath -Destination (Join-Path $faircampStageDir 'cover.jpg') -Force

    $flacPath = Join-Path $faircampStageDir "01 - $folderSuffix.flac"
    $metaArgs = @(
        '-metadata', "TITLE=$Title",
        '-metadata', "ARTIST=$PrimaryArtist",
        '-metadata', "ALBUM=$Title",
        '-metadata', "DATE=$ReleaseDate",
        '-metadata', "GENRE=$Genre",
        '-metadata', 'TRACKNUMBER=1'
    )
    if ($isrcCompact -ne 'PENDING-USISRC') { $metaArgs += @('-metadata', "ISRC=$isrcCompact") }
    Invoke-NativeCommand -FilePath 'ffmpeg' -ArgumentList (@(
        '-y', '-hide_banner', '-nostdin',
        '-i', $symphonicWavPath,
        '-map', '0:a:0',
        '-c:a', 'flac'
    ) + $metaArgs + @($flacPath))

    $purchaseComment = if ($PurchaseUrl) {
        "`nlink:`nlabel = Buy Lossless Bundle`nurl = $PurchaseUrl`n"
    } else { '' }
    $relEno = @"
> Faircamp release manifest ($Title)
> Keep release_downloads to opus/mp3 so the GitHub Pages site stays well under 1 GB.

title: $Title
date: $ReleaseDate

release_downloads:
- opus
- mp3
$purchaseComment
"@
    [System.IO.File]::WriteAllText((Join-Path $faircampStageDir 'release.eno'), $relEno.Trim() + "`n", [System.Text.UTF8Encoding]::new($false))
}

# ------------------------------------------------------------------ optional: 1080p YouTube visualizer
$ytVideoPath = $null
if ($RenderVisualizer) {
    $ytVideoPath = Join-Path $pkgDir "${folderSuffix}_youtube_1080p.mp4"
    Write-Host "Rendering 1080p YouTube visualizer -> $(Split-Path -Leaf $ytVideoPath)..."
    Invoke-NativeCommand -FilePath 'ffmpeg' -ArgumentList @(
        '-y', '-hide_banner', '-nostdin',
        '-loop', '1', '-framerate', '2', '-i', $coverOutPath,
        '-i', $symphonicWavPath,
        '-vf', 'scale=1080:1080:flags=lanczos,pad=1920:1080:(ow-iw)/2:(oh-ih)/2:black,format=yuv420p',
        '-c:v', 'libx264', '-preset', 'medium', '-tune', 'stillimage', '-crf', '18',
        '-c:a', 'aac', '-b:a', '320k',
        '-shortest', '-movflags', '+faststart',
        $ytVideoPath
    )
    $siteLink = Get-StudioConfigValue $config 'FaircampSiteUrl'
    if ([string]::IsNullOrWhiteSpace($siteLink)) { $siteLink = 'https://clevermisfits.com/briar-brimstone/' }
    $ytNotes = @"
YouTube Upload Checklist — $PrimaryArtist - $Title
===================================================
Video File : $(Split-Path -Leaf $ytVideoPath)
Title      : $PrimaryArtist - $Title (Official Audio)
Altered or synthetic content (YouTube Studio): YES (check this box)

Description:
------------
"$Title" by $PrimaryArtist
$(if ($StageFaircamp) { "Stream & Download Direct: $siteLink" })
$(if ($isrcHyphen -notlike 'PENDING*') { "ISRC: $isrcHyphen" })

Credits:
$(if ($traditional) { 'Words and melody: Traditional (public domain).' } else { "Lyrics by $PrimaryArtist." })
Music drafted with AI: $draftModel, weights licensed $draftLicense.
$(switch ($vocalSource) { 'own' { "Vocal voice source by $PrimaryArtist." } 'synthetic' { "Lead vocal: AI-generated by $draftModel, not the artist singing." } default { "Lead vocal: AI voice conversion ($voiceModel)." } })
Arrangement & mix by $PrimaryArtist.

$(if ($lyricsText) { "Lyrics:`n$lyricsText" } else { '' })
"@
    # Lines left out above (site link, pending ISRC) would leave gaps: keep at most one blank line.
    $ytNotes = $ytNotes -replace '(\r?\n)(\s*\r?\n){2,}', '$1$1'
    [System.IO.File]::WriteAllText((Join-Path $pkgDir 'youtube_upload_notes.txt'), $ytNotes.Trim() + "`n", [System.Text.UTF8Encoding]::new($false))
}

# ------------------------------------------------------------------ summary
Write-Host ''
Write-Host "Release Package: $Title ($PrimaryArtist)" -ForegroundColor Cyan
Write-Host ("  Loudness / Peak : {0} LUFS, LRA {1} LU, True Peak {2} dBTP" -f $integratedLufs.ToString('0.0', $inv), $loudnessRange.ToString('0.0', $inv), $truePeakDbtp.ToString('0.00', $inv))
Write-Host "  ISRC            : $isrcHyphen  (12-char: $isrcCompact)"
Write-Host "  Folder          : $pkgDir"
if ($faircampStageDir) { Write-Host "  Faircamp Staged : $faircampStageDir" -ForegroundColor Green }
if ($ytVideoPath)      { Write-Host "  YouTube MP4     : $ytVideoPath" -ForegroundColor Green }
foreach ($w in $qcWarnings) { Write-Host "  WARNING: $w" -ForegroundColor Yellow }

if (-not $NoClipboard) {
    Set-Clipboard -Value $submissionMd
    Write-Host 'Copied symphonic_submission.md to the clipboard.' -ForegroundColor Green
}
if (-not $NoExplorer) { Invoke-Item -LiteralPath $pkgDir }
