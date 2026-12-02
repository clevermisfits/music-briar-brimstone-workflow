#Requires -Version 7.0
<#
.SYNOPSIS
    Whisper audit of a song's vocal stem: checks every lyric line was actually sung.

.DESCRIPTION
    Transcribes the lead vocal stem with the Whisper voice auditor from the video engine
    (VideoEngineRoot in studio.config.local.json: transformers.js, ONNX on the CPU, word timestamps),
    then aligns the transcript word by word with the lyrics and reports each lyric line as:
        ok       at least 75% of its words heard, in order
        partial  40-75% heard (rushed, slurred or partly dropped: listen)
        MISSING  under 40% heard (most likely not sung)
    Repeated sections (choruses) are matched in order, so a dropped second chorus shows up too.

    By default it audits the newest export from Export-SongStems.ps1: the RVC vocal if there is one
    (RVC can garble words), otherwise the original vocal, and reads the lyrics from the draft's
    draft_meta.json. Results go to vocal_audit.json in the export folder.

    Whisper hears sung words less reliably than speech, so treat "partial" as "listen to this", not
    as proof. Whisper also sometimes skips a few seconds of a sung stem (large-v3-turbo skipped about
    40-50 s of The Raven that small.en heard), so a MISSING line between well-heard lines is worth a
    listen before regenerating. A run over a 3-minute stem takes
    a minute or two on the CPU.

.PARAMETER ExportDir
    Export folder from Export-SongStems.ps1. Default: the newest one in ComfyExportsDir.

.PARAMETER VocalWav
    Audit this WAV instead of a stem from -ExportDir (needs -LyricsPath).

.PARAMETER LyricsPath
    Lyrics file. Default: the lyrics stored in the draft's draft_meta.json. A bare name is also looked
    up in Lyrics\.

.PARAMETER Stem
    Which stem to audit: 'lead' (default: 01_vocals_rvc if present, else 02_vocals_orig), 'rvc',
    'orig' or 'both'.

.PARAMETER Model
    Whisper model for the engine (VOICE_ASR_MODEL; it must be a '_timestamped' ONNX export for word
    times). Default: onnx-community/whisper-large-v3-turbo_timestamped (about 70 s for a 3-minute stem,
    ~2.5 GB download on first use). On The Raven it heard 146 of 164 sung lyric words, where the engine's
    default whisper-small.en heard 97 (about 25 s). Pass -Model onnx-community/whisper-small.en_timestamped
    for a quick rough check.

.EXAMPLE
    pwsh -File Scripts/Test-VocalLyrics.ps1

.EXAMPLE
    pwsh -File Scripts/Test-VocalLyrics.ps1 -ExportDir workspace\ComfyExports\2026-11-27-raven-dark180-take01
#>
[CmdletBinding()]
param(
    [string]$ExportDir,
    [string]$VocalWav,
    [string]$LyricsPath,
    [ValidateSet('lead', 'rvc', 'orig', 'both')][string]$Stem = 'lead',
    [string]$Model = 'onnx-community/whisper-large-v3-turbo_timestamped'
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'StudioCommon.psm1') -Force

$OkRatio = 0.75
$PartialRatio = 0.40

$repo = Get-StudioRepoRoot
$config = Get-StudioConfig

# ------------------------------------------------------------------ engine
$engine = Resolve-StudioPath (Get-StudioConfigValue $config 'VideoEngineRoot')
if (-not $engine) { throw "VideoEngineRoot is not set in studio.config.local.json (the video-futurepedia-workflow folder with the Whisper auditor)." }
$asrFile = Join-Path $engine 'scripts\lib\asr.mjs'
$audioFile = Join-Path $engine 'scripts\lib\audio.mjs'
foreach ($f in $asrFile, $audioFile) { if (-not (Test-Path -LiteralPath $f)) { throw "Video engine file not found: $f" } }
if (-not (Get-Command node -ErrorAction SilentlyContinue)) { throw 'node is not on PATH (the Whisper auditor runs in Node).' }
if (-not (Test-Path -LiteralPath (Join-Path $engine 'node_modules\@huggingface\transformers'))) {
    throw "The video engine has no node_modules\@huggingface\transformers. Run 'npm install' in $engine."
}

# ------------------------------------------------------------------ what to audit
$targets = @()   # @{ Name; Wav }
$meta = $null
if ($VocalWav) {
    $wav = (Resolve-Path -LiteralPath (Resolve-StudioPath $VocalWav)).Path
    if (-not $LyricsPath) { throw '-VocalWav needs -LyricsPath.' }
    $targets += @{ Name = [IO.Path]::GetFileNameWithoutExtension($wav); Wav = $wav }
    $outDir = Split-Path -Parent $wav
}
else {
    $exportsRoot = Resolve-StudioPath $config.ComfyExportsDir
    if (-not $ExportDir) {
        $latest = Get-ChildItem -LiteralPath $exportsRoot -Directory |
            Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'track_meta.json') } |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if (-not $latest) { throw "No export with a track_meta.json in $exportsRoot. Run Scripts/Export-SongStems.ps1 first." }
        $ExportDir = $latest.FullName
    }
    $ExportDir = (Resolve-Path -LiteralPath (Resolve-StudioPath $ExportDir)).Path
    $meta = Get-Content -LiteralPath (Join-Path $ExportDir 'track_meta.json') -Raw | ConvertFrom-Json
    $outDir = $ExportDir
    $rvc = Join-Path $ExportDir '01_vocals_rvc.wav'
    $orig = Join-Path $ExportDir '02_vocals_orig.wav'
    $hasRvc = Test-Path -LiteralPath $rvc
    $want = switch ($Stem) {
        'lead' { if ($hasRvc) { 'rvc' } else { 'orig' } }
        'both' { if ($hasRvc) { 'rvc', 'orig' } else { 'orig' } }
        default { $Stem }
    }
    foreach ($w in $want) {
        $p = if ($w -eq 'rvc') { $rvc } else { $orig }
        if (-not (Test-Path -LiteralPath $p)) { throw "Stem not found: $p" }
        $targets += @{ Name = [IO.Path]::GetFileNameWithoutExtension($p); Wav = $p }
    }
}

# ------------------------------------------------------------------ lyrics
$lyricsText = $null
$lyricsSource = $null
if ($LyricsPath) {
    $lp = Resolve-StudioPath $LyricsPath
    if (-not (Test-Path -LiteralPath $lp)) { $lp = Join-Path $repo "Lyrics\$LyricsPath" }
    if (-not (Test-Path -LiteralPath $lp)) { throw "Lyrics file not found: $LyricsPath" }
    $lyricsText = Get-Content -LiteralPath $lp -Raw -Encoding utf8
    $lyricsSource = $lp
}
elseif ($meta -and $meta.source_wav) {
    $dmPath = Join-Path (Split-Path -Parent "$($meta.source_wav)") 'draft_meta.json'
    if (Test-Path -LiteralPath $dmPath) {
        $dm = Get-Content -LiteralPath $dmPath -Raw | ConvertFrom-Json
        if ($dm.lyrics) { $lyricsText = "$($dm.lyrics)"; $lyricsSource = $dmPath }
    }
}
if (-not $lyricsText) { throw 'No lyrics found: the draft has no draft_meta.json with lyrics. Pass -LyricsPath.' }

function ConvertTo-Tokens([string]$Text) {
    # Lowercase words without punctuation; numbers stay as digits.
    $t = $Text.ToLowerInvariant() -replace '[’‘]', "'" -replace "[^\p{L}\p{N}' ]", ' ' -replace "(^|\s)'|'(\s|$)", ' '
    @($t -split '\s+' | Where-Object { $_ })
}

$lines = @()
$section = ''
foreach ($raw in ($lyricsText -split "\r?\n")) {
    $l = $raw.Trim()
    if (-not $l) { continue }
    if ($l -match '^\[(.+)\]$') { $section = $Matches[1]; continue }
    $tok = ConvertTo-Tokens $l
    if ($tok.Count) { $lines += [pscustomobject]@{ Section = $section; Text = $l; Tokens = $tok } }
}
if (-not $lines) { throw 'The lyrics have no sung lines.' }

# ------------------------------------------------------------------ Whisper (video engine)
$node = @'
const [asrFile, audioFile, wav, out] = process.argv.slice(1);
const { pathToFileURL } = await import('node:url');
const fs = await import('node:fs/promises');
const { transcribe, ASR_MODEL } = await import(pathToFileURL(asrFile).href);
const { decodeAny } = await import(pathToFileURL(audioFile).href);
const x = await decodeAny(wav, 16000);
const words = await transcribe(x, 16000);
await fs.writeFile(out, JSON.stringify({ model: ASR_MODEL, words }));
'@

function Get-Similar([string]$a, [string]$b) {
    # Same word, or close enough that Whisper misspelt a sung word (one edit for 4+ letters, two for 8+).
    if ($a -eq $b) { return $true }
    $la = $a.Length; $lb = $b.Length
    $allowed = if ([math]::Min($la, $lb) -ge 8) { 2 } elseif ([math]::Min($la, $lb) -ge 4) { 1 } else { 0 }
    if ($allowed -eq 0 -or [math]::Abs($la - $lb) -gt $allowed) { return $false }
    $prev = 0..$lb
    for ($i = 1; $i -le $la; $i++) {
        $cur = @($i) + (1..$lb | ForEach-Object { 0 })
        for ($j = 1; $j -le $lb; $j++) {
            $cost = if ($a[$i - 1] -eq $b[$j - 1]) { 0 } else { 1 }
            $cur[$j] = [math]::Min([math]::Min($prev[$j] + 1, $cur[$j - 1] + 1), $prev[$j - 1] + $cost)
        }
        $prev = $cur
    }
    $prev[$lb] -le $allowed
}

$results = @()
foreach ($t in $targets) {
    Write-Host "Whisper: transcribing $($t.Name).wav ..." -ForegroundColor Cyan
    $tmp = Join-Path ([IO.Path]::GetTempPath()) "vocal_audit_$([guid]::NewGuid().ToString('N')).json"
    $env:VOICE_ASR_MODEL = $Model
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $nodeOut = & node --input-type=module -e $node $asrFile $audioFile $t.Wav $tmp 2>&1 | ForEach-Object { "$_" }
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $tmp)) {
        throw "Whisper transcription failed (exit $LASTEXITCODE):`n$(($nodeOut | Select-Object -Last 15) -join "`n")"
    }
    $asr = Get-Content -LiteralPath $tmp -Raw | ConvertFrom-Json
    Remove-Item -LiteralPath $tmp -Force
    $sw.Stop()

    # Heard words as tokens, each keeping the time of the Whisper word it came from.
    $heard = [Collections.Generic.List[object]]::new()
    foreach ($w in @($asr.words)) {
        foreach ($tok in (ConvertTo-Tokens "$($w.text)")) { $heard.Add([pscustomobject]@{ Tok = $tok; Start = [double]$w.start; End = [double]$w.end }) }
    }

    # Global alignment (LCS with fuzzy word match) of all lyric tokens against the heard tokens.
    $lyr = [Collections.Generic.List[object]]::new()
    for ($li = 0; $li -lt $lines.Count; $li++) { foreach ($tok in $lines[$li].Tokens) { $lyr.Add([pscustomobject]@{ Tok = $tok; Line = $li }) } }

    # Whisper often splits a compound ("never more" for "nevermore"): join two heard words when the joined
    # form is a lyric word.
    $vocab = [Collections.Generic.HashSet[string]]::new([string[]]@($lyr | ForEach-Object Tok))
    $merged = [Collections.Generic.List[object]]::new()
    for ($j = 0; $j -lt $heard.Count; $j++) {
        if ($j + 1 -lt $heard.Count) {
            $joined = $heard[$j].Tok + $heard[$j + 1].Tok
            if ($vocab.Contains($joined)) {
                $merged.Add([pscustomobject]@{ Tok = $joined; Start = $heard[$j].Start; End = $heard[$j + 1].End }); $j++; continue
            }
        }
        $merged.Add($heard[$j])
    }
    $heard = $merged
    $n = $lyr.Count; $m = $heard.Count
    $dp = New-Object 'int[,]' ($n + 1), ($m + 1)
    for ($i = $n - 1; $i -ge 0; $i--) {
        for ($j = $m - 1; $j -ge 0; $j--) {
            $dp[$i, $j] = if (Get-Similar $lyr[$i].Tok $heard[$j].Tok) { $dp[($i + 1), ($j + 1)] + 1 } else { [math]::Max($dp[($i + 1), $j], $dp[$i, ($j + 1)]) }
        }
    }
    $matchOf = @{}   # lyric token index -> heard token index
    $i = 0; $j = 0
    while ($i -lt $n -and $j -lt $m) {
        if ((Get-Similar $lyr[$i].Tok $heard[$j].Tok) -and $dp[$i, $j] -eq $dp[($i + 1), ($j + 1)] + 1) { $matchOf[$i] = $j; $i++; $j++ }
        elseif ($dp[($i + 1), $j] -ge $dp[$i, ($j + 1)]) { $i++ }
        else { $j++ }
    }

    $lineResults = @()
    $k = 0
    for ($li = 0; $li -lt $lines.Count; $li++) {
        $L = $lines[$li]; $hit = @()
        for ($q = 0; $q -lt $L.Tokens.Count; $q++, $k++) { if ($matchOf.ContainsKey($k)) { $hit += $heard[$matchOf[$k]] } }
        $ratio = $hit.Count / $L.Tokens.Count
        $status = if ($ratio -ge $OkRatio) { 'ok' } elseif ($ratio -ge $PartialRatio) { 'partial' } else { 'MISSING' }
        $lineResults += [pscustomobject][ordered]@{
            line = $li + 1; section = $L.Section; status = $status
            heard_ratio = [math]::Round($ratio, 2)
            start = if ($hit) { [math]::Round($hit[0].Start, 2) } else { $null }
            end   = if ($hit) { [math]::Round($hit[-1].End, 2) } else { $null }
            text  = $L.Text
        }
    }
    $matchedHeard = $matchOf.Count
    $results += [pscustomobject][ordered]@{
        stem = "$($t.Name).wav"; model = $asr.model; seconds = [math]::Round($sw.Elapsed.TotalSeconds, 1)
        lines_ok = @($lineResults | Where-Object status -eq 'ok').Count
        lines_partial = @($lineResults | Where-Object status -eq 'partial').Count
        lines_missing = @($lineResults | Where-Object status -eq 'MISSING').Count
        lyric_words_heard = "$matchedHeard of $n"
        extra_heard_words = $m - $matchedHeard
        transcript = (@($asr.words) | ForEach-Object text) -join ' '
        lines = $lineResults
    }
}

# ------------------------------------------------------------------ report
$report = [ordered]@{
    created = (Get-Date).ToString('o'); lyrics_source = $lyricsSource
    thresholds = [ordered]@{ ok = $OkRatio; partial = $PartialRatio }
    note = 'Whisper hears singing less reliably than speech: partial means listen, not proof.'
    stems = $results
}
$reportPath = Join-Path $outDir 'vocal_audit.json'
$report | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $reportPath -Encoding utf8

$colors = @{ ok = 'Green'; partial = 'Yellow'; MISSING = 'Red' }
foreach ($r in $results) {
    Write-Host ''
    Write-Host "$($r.stem)  ($($r.model), $($r.seconds) s): $($r.lines_ok) ok, $($r.lines_partial) partial, $($r.lines_missing) missing; lyric words heard $($r.lyric_words_heard)" -ForegroundColor Cyan
    foreach ($l in $r.lines) {
        $at = if ($null -ne $l.start) { '{0,6:0.0}s' -f $l.start } else { '     - ' }
        $txt = if ($l.text.Length -gt 70) { $l.text.Substring(0, 67) + '...' } else { $l.text }
        Write-Host ("  {0,-7} {1} {2,3:0}%  [{3}] {4}" -f $l.status, $at, ($l.heard_ratio * 100), $l.section, $txt) -ForegroundColor $colors[$l.status]
    }
}
Write-Host ''
Write-Host "Report: $reportPath"
$bad = @($results | ForEach-Object { $_.lines } | Where-Object status -ne 'ok').Count
if ($bad) { Write-Host "$bad line(s) to listen to. 'MISSING' lines were most likely not sung: regenerate the take or give them more room (longer -Duration, shorter lyrics)." -ForegroundColor Yellow }
