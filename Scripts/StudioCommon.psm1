# Shared helpers for the studio scripts. Import with:
#   Import-Module (Join-Path $PSScriptRoot 'StudioCommon.psm1') -Force

$script:RepoRoot = Split-Path -Parent $PSScriptRoot

function Get-StudioRepoRoot {
    $script:RepoRoot
}

function Get-StudioConfigPath {
    Join-Path $script:RepoRoot 'studio.config.local.json'
}

function Get-StudioConfig {
    # Loads studio.config.local.json, or throws with the command that creates it.
    [CmdletBinding()]
    param()
    $path = Get-StudioConfigPath
    if (-not (Test-Path -LiteralPath $path)) {
        $example = Join-Path $script:RepoRoot 'studio.config.example.json'
        throw ("studio.config.local.json not found in $script:RepoRoot.`n" +
               "Create it from the template, then replace every <placeholder> with a real path:`n" +
               "    Copy-Item '$example' '$path'")
    }
    try {
        Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
    }
    catch {
        throw "studio.config.local.json is not valid JSON: $($_.Exception.Message)"
    }
}

function Get-StudioConfigValue {
    # Returns a config value, or $null when the key is absent (safe under StrictMode).
    param(
        [Parameter(Mandatory)]$Config,
        [Parameter(Mandatory)][string]$Key
    )
    $prop = $Config.PSObject.Properties[$Key]
    if ($prop) { $prop.Value } else { $null }
}

function Resolve-StudioPath {
    # Expands %VARS% and resolves relative paths against the repo root.
    param([string]$Value)
    if ([string]::IsNullOrWhiteSpace($Value)) { return $null }
    $expanded = [Environment]::ExpandEnvironmentVariables($Value)
    if ([System.IO.Path]::IsPathRooted($expanded)) { return $expanded }
    Join-Path $script:RepoRoot $expanded
}

function Set-StudioConfigValue {
    # Adds or replaces one key in studio.config.local.json, keeping the other keys and their order.
    param(
        [Parameter(Mandatory)][string]$Key,
        [AllowEmptyString()][string]$Value
    )
    $path = Get-StudioConfigPath
    $config = Get-StudioConfig
    if ($config.PSObject.Properties[$Key]) { $config.$Key = $Value }
    else { $config | Add-Member -NotePropertyName $Key -NotePropertyValue $Value }
    $json = $config | ConvertTo-Json -Depth 10
    [System.IO.File]::WriteAllText($path, $json + [Environment]::NewLine, [System.Text.UTF8Encoding]::new($false))
}

function Get-ComfyModelsDir {
    # ComfyUiModelsDir when set (e.g. Comfy Desktop's shared models folder), else <ComfyUiRoot>\models.
    param([Parameter(Mandatory)]$Config)
    $configured = Resolve-StudioPath (Get-StudioConfigValue $Config 'ComfyUiModelsDir')
    if ($configured) { return $configured }
    Join-Path (Resolve-StudioPath $Config.ComfyUiRoot) 'models'
}

function Test-ComfyApi {
    # Returns ComfyUI's /system_stats object if the server answers, otherwise $null.
    param([Parameter(Mandatory)][string]$Url, [int]$TimeoutSec = 5)
    try { Invoke-RestMethod -Uri ($Url.TrimEnd('/') + '/system_stats') -TimeoutSec $TimeoutSec }
    catch { $null }
}

function Invoke-NativeCommand {
    # Runs an executable and throws if it exits non-zero.
    param(
        [Parameter(Mandatory)][string]$FilePath,
        [string[]]$ArgumentList = @()
    )
    & $FilePath @ArgumentList
    if ($LASTEXITCODE -ne 0) {
        throw "Command failed (exit $LASTEXITCODE): $FilePath $($ArgumentList -join ' ')"
    }
}

# ---------------------------------------------------------------------------------------------
# ComfyUI API helpers (PowerShell 7: they use ConvertFrom-Json -AsHashtable and Invoke-RestMethod -Form)

function Assert-ComfyServer {
    # Returns /system_stats, or throws with how to start ComfyUI.
    param([Parameter(Mandatory)][string]$Url)
    $stats = Test-ComfyApi $Url
    if (-not $stats) {
        throw ("ComfyUI is not answering at $Url. Start Comfy Desktop, or run:`n" +
               "    pwsh -File Scripts/Start-ComfyHeadless.ps1")
    }
    $stats
}

function Import-ComfyWorkflow {
    # Loads an API-format workflow as nested ordered hashtables, ready to edit and submit.
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { throw "Workflow not found: $Path" }
    Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json -AsHashtable -Depth 50
}

function Find-ComfyNode {
    # Returns the id of the single node whose _meta.title equals -Title.
    param([Parameter(Mandatory)]$Workflow, [Parameter(Mandatory)][string]$Title)
    $ids = @($Workflow.Keys | Where-Object { $Workflow[$_]['_meta'] -and $Workflow[$_]['_meta']['title'] -eq $Title })
    if ($ids.Count -ne 1) { throw "Expected one node titled '$Title' in the workflow, found $($ids.Count)." }
    $ids[0]
}

function Invoke-ComfyFree {
    # Asks ComfyUI to unload models and free VRAM before the next job (applied when that job starts).
    param([Parameter(Mandatory)][string]$Url)
    $body = @{ unload_models = $true; free_memory = $true } | ConvertTo-Json
    $null = Invoke-RestMethod -Method Post -Uri ($Url.TrimEnd('/') + '/free') -Body $body -ContentType 'application/json'
}

function Submit-ComfyPrompt {
    # Queues a workflow; returns the prompt_id. Shows ComfyUI's validation errors if it is rejected.
    param([Parameter(Mandatory)][string]$Url, [Parameter(Mandatory)]$Workflow, [string]$ClientId = [guid]::NewGuid().ToString())
    $body = @{ prompt = $Workflow; client_id = $ClientId } | ConvertTo-Json -Depth 50
    try {
        $r = Invoke-RestMethod -Method Post -Uri ($Url.TrimEnd('/') + '/prompt') -Body $body -ContentType 'application/json'
    }
    catch {
        $detail = if ($_.ErrorDetails -and $_.ErrorDetails.Message) { $_.ErrorDetails.Message } else { $_.Exception.Message }
        throw "ComfyUI rejected the workflow:`n$detail"
    }
    $r.prompt_id
}

function Wait-ComfyPrompt {
    # Polls /history until the prompt finishes; returns its history entry. Throws on error or timeout.
    param(
        [Parameter(Mandatory)][string]$Url,
        [Parameter(Mandatory)][string]$PromptId,
        [int]$TimeoutSec = 1800,
        [string]$Activity = 'ComfyUI job',
        # Optional: runs on every poll (e.g. to sample GPU memory while the job runs).
        [scriptblock]$OnPoll
    )
    $base = $Url.TrimEnd('/')
    $start = Get-Date
    while ($true) {
        if ($OnPoll) { & $OnPoll }
        $entry = (Invoke-RestMethod -Uri "$base/history/$PromptId" -TimeoutSec 30).$PromptId
        if ($entry -and $entry.status -and $entry.status.completed) { break }
        if ($entry -and $entry.status -and $entry.status.status_str -eq 'error') { break }
        $elapsed = [int]((Get-Date) - $start).TotalSeconds
        if ($elapsed -gt $TimeoutSec) { throw "$Activity did not finish within $TimeoutSec s (prompt $PromptId)." }
        Write-Progress -Activity $Activity -Status "running for $elapsed s"
        Start-Sleep -Seconds 2
    }
    Write-Progress -Activity $Activity -Completed
    if ($entry.status.status_str -ne 'success') {
        $errors = @($entry.status.messages | Where-Object { $_[0] -eq 'execution_error' } | ForEach-Object {
            "node $($_[1].node_id) ($($_[1].node_type)): $($_[1].exception_message)" })
        throw "$Activity failed (prompt $PromptId):`n" + ($errors -join "`n")
    }
    $entry
}

function Get-ComfyOutputFiles {
    # Lists the audio files a finished prompt reported, as objects with NodeId and Path.
    param([Parameter(Mandatory)]$History, [Parameter(Mandatory)][string]$OutputDir)
    foreach ($prop in $History.outputs.PSObject.Properties) {
        foreach ($a in @($prop.Value.audio)) {
            if (-not $a -or -not $a.filename) { continue }
            $sub = if ($a.subfolder) { $a.subfolder } else { '' }
            [pscustomobject]@{ NodeId = $prop.Name; Path = Join-Path (Join-Path $OutputDir $sub) $a.filename }
        }
    }
}

function Send-ComfyUpload {
    # Uploads a file into ComfyUI's input folder; returns the 'subfolder/name' that LoadAudio expects.
    param([Parameter(Mandatory)][string]$Url, [Parameter(Mandatory)][string]$Path, [string]$Subfolder = 'music-briar-brimstone')
    $form = @{ image = Get-Item -LiteralPath $Path; type = 'input'; subfolder = $Subfolder; overwrite = 'true' }
    $r = Invoke-RestMethod -Method Post -Uri ($Url.TrimEnd('/') + '/upload/image') -Form $form
    if ($r.subfolder) { "$($r.subfolder)/$($r.name)" } else { $r.name }
}

function Get-AudioStreamInfo {
    # ffprobe summary of an audio file's first stream.
    param([Parameter(Mandatory)][string]$Path)
    $json = & ffprobe -v error -select_streams a:0 -show_entries stream=codec_name,sample_fmt,sample_rate,channels,bits_per_sample -show_entries format=duration -of json $Path | Out-String
    if ($LASTEXITCODE -ne 0) { throw "ffprobe could not read $Path" }
    $p = $json | ConvertFrom-Json
    $s = $p.streams[0]
    [pscustomobject]@{
        Codec      = $s.codec_name
        SampleFmt  = $s.sample_fmt
        SampleRate = [int]$s.sample_rate
        Channels   = [int]$s.channels
        Bits       = [int]$s.bits_per_sample
        Duration   = [math]::Round([double]::Parse($p.format.duration, [System.Globalization.CultureInfo]::InvariantCulture), 3)
    }
}

function ConvertTo-StudioSlug {
    # 'My Song (v2)!' -> 'my-song-v2'
    param([Parameter(Mandatory)][string]$Text)
    $slug = ($Text.ToLowerInvariant() -replace '[^a-z0-9]+', '-').Trim('-')
    if (-not $slug) { throw "'$Text' has no letters or digits to make a folder name from." }
    if ($slug.Length -gt 60) { $slug = $slug.Substring(0, 60).TrimEnd('-') }
    $slug
}

function Find-SchemaComboValues {
    # Allowed values of a COMBO input in Workflows/node_schemas.json (empty if stripped or not a combo).
    param([Parameter(Mandatory)]$Schemas, [Parameter(Mandatory)][string]$ClassType, [Parameter(Mandatory)][string]$InputName)
    $node = $Schemas['nodes'][$ClassType]
    if (-not $node) { return @() }
    foreach ($section in 'required', 'optional') {
        if ($node['input'].Contains($section) -and $node['input'][$section].Contains($InputName)) {
            $spec = $node['input'][$section][$InputName]
            if ($spec[0] -is [System.Collections.IList] -and $spec[0] -isnot [string]) { return @($spec[0]) }
            if ($spec[0] -eq 'COMBO' -and $spec.Count -gt 1 -and $spec[1].Contains('options')) { return @($spec[1]['options']) }
        }
    }
    @()
}

# ------------------------------------------------------------------ lyrics
# YuE2 (Graph A and C) reads lyrics as [Section] blocks separated by blank lines; its model card and
# docs use [Verse] and [Chorus] and publish no full tag list or line-length rule. These are the common
# song-section tags; any other tag only draws a note.
$script:LyricSectionTags = @('intro', 'verse', 'pre-chorus', 'chorus', 'post-chorus', 'bridge', 'hook', 'interlude', 'outro')
# ACE-Step 1.5 (the fallback drafter, New-SongDraftAceStep.ps1): section tags its official examples
# use (base name, before any ' - description') and the ending tags they close with.
$script:AceStepSectionTags = @('intro', 'verse', 'pre-chorus', 'chorus', 'final chorus', 'post-chorus', 'bridge',
    'breakdown', 'hook', 'interlude', 'instrumental', 'instrumental break', 'guitar solo', 'solo', 'outro')
$script:LyricEndTags = @('final chord', 'final guitar strum', 'song ends abruptly', 'song fades out', 'instrumental fades out')

function Get-SyllableCount {
    # Rough English syllable count (vowel groups, silent final e). Good enough for line-length checks
    # and duration estimates, not for scansion.
    param([Parameter(Mandatory)][AllowEmptyString()][string]$Text)
    $total = 0
    foreach ($m in [regex]::Matches($Text.ToLowerInvariant(), "[a-z][a-z']*")) {
        $w = $m.Value.Replace("'", '')
        $n = [regex]::Matches($w, '[aeiouy]+').Count
        if ($n -gt 1 -and ($w -match '[^aeiouyl]e$' -or $w -match '[aeiouy]le$')) { $n-- }  # silent final e: place, hole (not table)
        elseif ($n -gt 1 -and $w -match '[^aeiouytd]ed$') { $n-- }  # silent -ed: filled, raised (not ended)
        $total += [math]::Max(1, $n)
    }
    $total
}

function Get-LyricStats {
    # Parses a lyric sheet: sung lines with syllable counts, and sections (tag, base name,
    # description, line count).
    param([Parameter(Mandatory)][string]$Lyrics)
    $sections = [System.Collections.Generic.List[object]]::new()
    $lines = [System.Collections.Generic.List[object]]::new()
    $current = $null
    $n = 0
    foreach ($raw in ($Lyrics -split "`r?`n")) {
        $n++
        $line = $raw.Trim()
        if (-not $line) { continue }
        if ($line -match '^\[(?<tag>[^\]]+)\]$') {
            $tag = $Matches['tag'].Trim()
            $parts = $tag -split '\s+-\s+', 2
            $current = [pscustomobject]@{
                Tag = $tag; Base = ($parts[0].Trim().ToLowerInvariant() -replace '\s*\d+$', '')
                Description = if ($parts.Count -gt 1) { $parts[1].Trim() } else { '' }; Lines = 0; LineNumber = $n
            }
            $sections.Add($current)
            continue
        }
        if ($current) { $current.Lines++ }
        $lines.Add([pscustomobject]@{ LineNumber = $n; Text = $line; Syllables = (Get-SyllableCount $line) })
    }
    [pscustomobject]@{
        Lines     = $lines
        Sections  = $sections
        Syllables = ($lines | Measure-Object -Property Syllables -Sum).Sum
    }
}

function Test-LyricSheet {
    # Returns warnings for a YuE2 lyric sheet: text before the first [Section] tag, tags that are not
    # common section names, sections with no lines, and sections not preceded by a blank line.
    # YuE2 documents no syllable rule, so line length is not checked.
    param([Parameter(Mandatory)][string]$Lyrics)
    $stats = Get-LyricStats $Lyrics
    $warnings = [System.Collections.Generic.List[string]]::new()
    if (-not $stats.Sections.Count) {
        $warnings.Add('No [Section] tags. YuE2 expects lyrics in tagged blocks such as [Verse] and [Chorus], separated by blank lines.')
        return $warnings
    }
    $first = $stats.Sections[0].LineNumber
    $orphans = @($stats.Lines | Where-Object LineNumber -lt $first)
    if ($orphans.Count) { $warnings.Add("$($orphans.Count) line(s) come before the first section tag (line $first); put them under a tag.") }
    $raw = $Lyrics -split "`r?`n"
    foreach ($s in $stats.Sections) {
        if ($s.Base -notin $script:LyricSectionTags) {
            $warnings.Add("line $($s.LineNumber): [$($s.Tag)] is not a common section tag ($($script:LyricSectionTags -join ', ')); YuE2 publishes no tag list, so listen for how it is handled.")
        }
        if ($s.Lines -eq 0) {
            $warnings.Add("line $($s.LineNumber): [$($s.Tag)] has no lines. YuE2 documents no instrumental-section tag; put instrumental parts in the ABC score or the style instead.")
        }
        if ($s.LineNumber -gt 1 -and $raw[$s.LineNumber - 2].Trim()) {
            $warnings.Add("line $($s.LineNumber): [$($s.Tag)] is not preceded by a blank line; YuE2's examples separate sections with one.")
        }
    }
    $warnings
}


function Test-AceStepLyricSheet {
    # Returns warnings against ACE-Step 1.5's lyric guidance: 6-10 syllables per line, known section
    # tags with short descriptions, an outro of 0-3 lines, and an ending tag last.
    param([Parameter(Mandatory)][string]$Lyrics, [int]$MaxSyllables = 10)
    $stats = Get-LyricStats $Lyrics
    $warnings = [System.Collections.Generic.List[string]]::new()
    $long = @($stats.Lines | Where-Object Syllables -gt $MaxSyllables)
    if ($long.Count) {
        $examples = ($long | Select-Object -First 3 | ForEach-Object { "line $($_.LineNumber) ($($_.Syllables))" }) -join ', '
        $warnings.Add("$($long.Count) of $($stats.Lines.Count) lines run over $MaxSyllables syllables ($examples). ACE-Step sings 6-10 best; split long lines at their commas.")
    }
    foreach ($s in $stats.Sections) {
        # '<instrument> solo' is fine for any instrument ([Guitar Solo], [Harmonica Solo], [Trumpet Solo]).
        if ($s.Base -notin $script:AceStepSectionTags -and $s.Base -notin $script:LyricEndTags -and $s.Base -notmatch '^[a-z ]+ solo$') {
            $warnings.Add("line $($s.LineNumber): [$($s.Tag)] is not a tag ACE-Step's examples use (e.g. [Verse], [Chorus], [Bridge], [Guitar Solo], [Instrumental Break - ...], [Outro - ...]).")
        }
        if (($s.Description -split '\s+').Count -gt 4) {
            $warnings.Add("line $($s.LineNumber): [$($s.Tag)] has a long description; keep it to 1-4 words or it may be sung.")
        }
        if ($s.Base -eq 'outro' -and $s.Lines -gt 3) { $warnings.Add("line $($s.LineNumber): the outro has $($s.Lines) lines; official examples keep 0-3.") }
    }
    $last = $stats.Sections | Select-Object -Last 1
    if (-not $last -or $last.Base -notin $script:LyricEndTags) {
        $warnings.Add("No ending tag after the outro; end with one of: $(($script:LyricEndTags | ForEach-Object { "[$((Get-Culture).TextInfo.ToTitleCase($_))]" }) -join ', ').")
    }
    $warnings
}

function Get-LyricDurationEstimate {
    # Seconds for a draft: sung syllables / rate (calibrated against the vocal-end time, so it already
    # covers the intro), plus 4 bars per instrumental section after the intro, plus 2 bars of tail.
    param([Parameter(Mandatory)][string]$Lyrics, [Parameter(Mandatory)][double]$SyllablesPerSec,
          [Parameter(Mandatory)][int]$Bpm, [int]$BeatsPerBar = 4)
    $stats = Get-LyricStats $Lyrics
    $barSec = 60.0 / $Bpm * $BeatsPerBar
    $breaks = @($stats.Sections | Where-Object { $_.Lines -eq 0 -and $_.Base -ne 'intro' -and $_.Base -notin $script:LyricEndTags }).Count
    $sec = $stats.Syllables / $SyllablesPerSec + ($breaks * 4 + 2) * $barSec
    [pscustomobject]@{
        Seconds = [math]::Round([math]::Min(600, [math]::Max(20, $sec)), 1)
        Syllables = $stats.Syllables; InstrumentalBreaks = $breaks; BarSec = [math]::Round($barSec, 3)
    }
}


# ------------------------------------------------------------------ YuE2 ABC scores
function ConvertTo-KeySpec {
    # 'A minor', 'Am', 'F#m', 'Bb', 'Eb major', 'Ador' -> [pscustomobject]{ Tonic; Mode; Name }.
    # Returns $null if the text is not a key. Name is 'D minor', 'Bb major', 'A dorian', ...
    param([AllowEmptyString()][string]$Key)
    $k = "$Key".Trim() -replace '♯', '#' -replace '♭', 'b'
    if ($k -notmatch '^(?<note>[A-Ga-g])(?<acc>[#b]?)\s*(?<mode>[A-Za-z]*)$') { return $null }
    $tonic = $Matches['note'].ToUpperInvariant() + $Matches['acc']
    $m = $Matches['mode']
    $mode = switch -Regex -CaseSensitive ($m) {
        '^$|^(?i:maj|major|ion|ionian)$' { 'major'; break }
        '^m$|^(?i:min|minor|aeo|aeolian)$' { 'minor'; break }
        '^(?i:dor|dorian)$' { 'dorian'; break }
        '^(?i:mix|mixolydian)$' { 'mixolydian'; break }
        '^(?i:phr|phrygian)$' { 'phrygian'; break }
        '^(?i:lyd|lydian)$' { 'lydian'; break }
        '^(?i:loc|locrian)$' { 'locrian'; break }
        '^M$' { 'major'; break }
        default { $null }
    }
    if (-not $mode) { return $null }
    [pscustomobject]@{ Tonic = $tonic; Mode = $mode; Name = "$tonic $mode" }
}

function Get-AbcHeader {
    # Reads the first meter (M:), unit length (L:), tempo (Q:) and key (K:) fields of a YuE2 ABC score.
    # QuarterBpm is the tempo in quarter notes per minute (Q:3/8=60 is 90), which is what a DAW grid uses.
    param([Parameter(Mandatory)][AllowEmptyString()][string]$Abc)
    $h = [ordered]@{ Meter = $null; Unit = $null; Tempo = $null; QuarterBpm = $null; Key = $null; KeyName = $null }
    foreach ($line in ($Abc -split "`r?`n")) {
        if ($line -notmatch '^\s*(?<f>[MLQK]):\s*(?<v>.*?)\s*$') { continue }
        $f = $Matches['f']; $v = $Matches['v']
        switch ($f) {
            'M' { if (-not $h.Meter) { $h.Meter = $v } }
            'L' { if (-not $h.Unit) { $h.Unit = $v } }
            'Q' { if (-not $h.Tempo) { $h.Tempo = $v } }
            'K' { if (-not $h.Key) { $h.Key = ($v -split '\s+')[0] } }
        }
    }
    if ($h.Tempo -match '^(?:(?<n>\d+)/(?<d>\d+)\s*=\s*)?(?<bpm>\d+(?:\.\d+)?)$') {
        $beat = if ($Matches['n']) { [double]$Matches['n'] / [double]$Matches['d'] } else { 0.25 }
        $h.QuarterBpm = [math]::Round([double]$Matches['bpm'] * $beat * 4, 1)
    }
    $spec = ConvertTo-KeySpec $h.Key
    if ($spec) { $h.KeyName = $spec.Name }
    [pscustomobject]$h
}

function Set-AbcTempo {
    # Rewrites the first Q: field to the given quarter-note BPM, keeping the score's beat unit
    # (Q:3/8=60 stays a dotted-quarter tempo). Adds Q:1/4=<bpm> after L: (or M:) when the score has
    # none. Only the tempo is safe to rewrite: changing K: or M: without rewriting the notes would
    # change the music, not just its label.
    param([Parameter(Mandatory)][string]$Abc, [Parameter(Mandatory)][double]$Bpm)
    $rx = [regex]'(?m)^\s*Q:[ \t]*(?:(?<n>\d+)/(?<d>\d+)\s*=)?.*$'
    $m = $rx.Match($Abc)
    if ($m.Success) {
        $n = if ($m.Groups['n'].Success) { [int]$m.Groups['n'].Value } else { 1 }
        $d = if ($m.Groups['d'].Success) { [int]$m.Groups['d'].Value } else { 4 }
        $q = 'Q:{0}/{1}={2}' -f $n, $d, [math]::Round($Bpm / (4.0 * $n / $d))
        return $rx.Replace($Abc, $q, 1)
    }
    $q = 'Q:1/4={0}' -f [math]::Round($Bpm)
    $anchor = [regex]'(?m)^\s*[LM]:.*$'
    $last = $anchor.Matches($Abc) | Select-Object -First 2 | Select-Object -Last 1
    if (-not $last) { return "$q`n$Abc" }
    $Abc.Insert($last.Index + $last.Length, "`n$q")
}

# ------------------------------------------------------------------ tempo measurement
# AudioGetTempo (audio-separation-nodes-comfyui) fails in this ComfyUI's Python (librosa/numba error),
# so tempo is measured here: ffmpeg decodes to mono 22.05 kHz float, then a spectral-flux onset
# envelope is autocorrelated over 60-200 BPM with a mild preference for 120 BPM (the usual
# beat-tracker prior). Like any onset-based estimate it can land on half or double the felt tempo.
$script:TempoTypeLoaded = $false
function Initialize-TempoEstimator {
    if ($script:TempoTypeLoaded -or ('StudioTempo' -as [type])) { $script:TempoTypeLoaded = $true; return }
    Add-Type -TypeDefinition @'
using System;
public static class StudioTempo {
    static void Fft(double[] re, double[] im) {
        int n = re.Length;
        for (int i = 1, j = 0; i < n; i++) {
            int bit = n >> 1;
            for (; (j & bit) != 0; bit >>= 1) j ^= bit;
            j ^= bit;
            if (i < j) { double t = re[i]; re[i] = re[j]; re[j] = t; t = im[i]; im[i] = im[j]; im[j] = t; }
        }
        for (int len = 2; len <= n; len <<= 1) {
            double ang = -2 * Math.PI / len;
            double wr = Math.Cos(ang), wi = Math.Sin(ang);
            for (int i = 0; i < n; i += len) {
                double cr = 1, ci = 0;
                for (int k = 0; k < len / 2; k++) {
                    int a = i + k, b = i + k + len / 2;
                    double xr = re[b] * cr - im[b] * ci, xi = re[b] * ci + im[b] * cr;
                    re[b] = re[a] - xr; im[b] = im[a] - xi; re[a] += xr; im[a] += xi;
                    double t = cr * wr - ci * wi; ci = cr * wi + ci * wr; cr = t;
                }
            }
        }
    }
    // Returns { bpm, confidence } for mono float samples.
    public static double[] Estimate(float[] x, int sr) {
        const int win = 2048, hop = 512;
        int frames = (x.Length - win) / hop;
        if (frames < 64) return new double[] { 0, 0 };
        double[] hann = new double[win];
        for (int i = 0; i < win; i++) hann[i] = 0.5 - 0.5 * Math.Cos(2 * Math.PI * i / win);
        int bins = win / 2;
        double[] prev = new double[bins];
        double[] env = new double[frames];
        double[] re = new double[win], im = new double[win];
        for (int f = 0; f < frames; f++) {
            int o = f * hop;
            for (int i = 0; i < win; i++) { re[i] = x[o + i] * hann[i]; im[i] = 0; }
            Fft(re, im);
            double flux = 0;
            for (int k = 1; k < bins; k++) {
                double mag = Math.Log(1 + 100 * Math.Sqrt(re[k] * re[k] + im[k] * im[k]));
                double d = mag - prev[k];
                if (d > 0) flux += d;
                prev[k] = mag;
            }
            env[f] = flux;
        }
        // Remove the slow trend (moving average over ~1 s) and half-wave rectify.
        int avg = Math.Max(1, sr / hop);
        double[] e = new double[frames];
        double run = 0;
        for (int f = 0; f < frames; f++) {
            run += env[f];
            if (f >= avg) run -= env[f - avg];
            double m = run / Math.Min(f + 1, avg);
            e[f] = Math.Max(0, env[f] - m);
        }
        double fps = (double)sr / hop;
        int minLag = (int)Math.Floor(fps * 60 / 200), maxLag = (int)Math.Ceiling(fps * 60 / 60);
        double[] ac = new double[maxLag + 2];
        for (int lag = minLag - 1; lag <= maxLag + 1; lag++) {
            double s = 0;
            for (int f = lag; f < frames; f++) s += e[f] * e[f - lag];
            ac[lag] = s / (frames - lag);
        }
        double best = -1, sum = 0; int bestLag = minLag; int count = 0;
        for (int lag = minLag; lag <= maxLag; lag++) {
            double bpm = 60 * fps / lag;
            double prior = Math.Exp(-0.5 * Math.Pow(Math.Log(bpm / 120.0, 2) / 1.0, 2));
            double score = ac[lag] * prior;
            sum += score; count++;
            if (score > best) { best = score; bestLag = lag; }
        }
        double a = ac[bestLag - 1], b = ac[bestLag], c = ac[bestLag + 1];
        double den = a - 2 * b + c;
        double shift = den != 0 ? 0.5 * (a - c) / den : 0;
        if (Math.Abs(shift) > 1) shift = 0;
        double tempo = 60 * fps / (bestLag + shift);
        double conf = sum > 0 ? best / (sum / count) : 0;
        return new double[] { tempo, conf };
    }
}
'@
    $script:TempoTypeLoaded = $true
}

function Measure-AudioTempo {
    # Estimated tempo of an audio file in BPM (quarter notes if the music has a clear quarter pulse),
    # with a confidence ratio (best score / mean score; under about 1.5 means no clear pulse).
    param([Parameter(Mandatory)][string]$Path, [double]$MaxSeconds = 120)
    Initialize-TempoEstimator
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ("studio-tempo-{0}.f32" -f [guid]::NewGuid())
    try {
        & ffmpeg -v error -y -t $MaxSeconds -i $Path -af 'pan=mono|c0=0.5*c0+0.5*c1,aresample=22050' -f f32le -acodec pcm_f32le $tmp 2>$null
        if ($LASTEXITCODE -ne 0) {
            & ffmpeg -v error -y -t $MaxSeconds -i $Path -af 'aresample=22050' -ac 1 -f f32le -acodec pcm_f32le $tmp 2>$null
            if ($LASTEXITCODE -ne 0) { throw "ffmpeg could not decode $Path" }
        }
        $bytes = [IO.File]::ReadAllBytes($tmp)
        $samples = [float[]]::new($bytes.Length / 4)
        [Buffer]::BlockCopy($bytes, 0, $samples, 0, $samples.Length * 4)
        $r = [StudioTempo]::Estimate($samples, 22050)
        [pscustomobject]@{ Bpm = [math]::Round($r[0], 1); Confidence = [math]::Round($r[1], 2) }
    }
    finally { Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue }
}

Export-ModuleMember -Function Measure-AudioTempo, ConvertTo-KeySpec, Get-AbcHeader, Set-AbcTempo, Get-SyllableCount, Get-LyricStats, Test-LyricSheet, Test-AceStepLyricSheet, Get-LyricDurationEstimate, Get-StudioRepoRoot, Get-StudioConfigPath, Get-StudioConfig, Get-StudioConfigValue,
    Resolve-StudioPath, Set-StudioConfigValue, Get-ComfyModelsDir, Test-ComfyApi, Invoke-NativeCommand,
    Assert-ComfyServer, Import-ComfyWorkflow, Find-ComfyNode, Invoke-ComfyFree, Submit-ComfyPrompt, Wait-ComfyPrompt,
    Get-ComfyOutputFiles, Send-ComfyUpload, Get-AudioStreamInfo, ConvertTo-StudioSlug, Find-SchemaComboValues
