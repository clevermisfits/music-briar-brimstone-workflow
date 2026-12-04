#Requires -Version 7.0
<#
.SYNOPSIS
    Turns a song's YuE2 ABC score and lyric into a guitar chord chart, a lead sheet and a guide MIDI.

.DESCRIPTION
    YuE2's plan job writes an ABC score whose vocal part carries a chord symbol on (nearly) every bar.
    This script reads that score and the lyric and writes, in one folder:

        chord_chart.txt   chords over the lyric lines, section by section, with a bar grid for each
                          section and guitar shapes for every chord used
        lead_sheet.abc    the vocal melody with chord symbols, section labels and the lyric under the notes
        lead_sheet.xhtml  that lead sheet engraved by abcm2ps (opens in any browser; print it from there)
        lead_sheet.pdf    the same, printed by Microsoft Edge in headless mode (skipped with -NoPdf or
                          when Edge is not found)
        guide.mid         the whole score (vocal and instrument lines, plus abc2midi's chord backing),
                          to load into MorningDAW as a guide track

    The score is YuE2's PLAN, not a transcription of the take. YuE2 does not follow its score exactly,
    so the take can differ from the written melody, and it may add or repeat lines. The chords are the
    safer part. Check the melody, and the chord positions within a line, by ear.

    How the lyric is placed: when the score's sung sections (those with vocal notes) match the lyric's
    [Section] blocks one for one by name, they are paired in order. When the planner grouped the lyric
    its own way (a verse and pre-chorus merged, verses run together, a held last note in an
    interlude), runs of lyric lines are assigned to the sung sections in order so that each section's
    syllables come closest to its note count, with cuts inside a lyric section allowed only when they
    fit much better. Each section's bars are then split evenly across its lyric lines.
    Notes after the last rest of a line move to the next line when that fits the syllable counts better
    (a pickup). Syllables are split by a simple English rule and laid one per note; spare notes hold the
    last syllable, and spare syllables share the last note. The chart lists the lines where notes and
    syllables did not match, which are the ones to check first.

    Tools: abcm2ps (engraving) and abc2midi (MIDI), from AbcM2psExe / Abc2MidiExe in
    studio.config.local.json or from PATH; Microsoft Edge (EdgeExe, or its usual install folder) for the PDF.
    Any one missing only skips its output.

.PARAMETER ExportDir
    Export folder from Export-SongStems.ps1. The score is the winning take's .abc next to its WAV in
    the draft folder, and the title and lyric come from that draft's draft_meta.json.
    Default: the newest export in ComfyExportsDir. Ignored when -AbcPath is given.

.PARAMETER AbcPath
    Use this ABC score instead (for example a planned score in Lyrics\). A bare name is also looked up
    in Lyrics\. Pass -LyricsPath too, or the chart has chords only.

.PARAMETER LyricsPath
    Lyric file. Default: the lyric in the draft's draft_meta.json. A bare name is also looked up in Lyrics\.

.PARAMETER Title
    Song title. Default: the draft's title, or the ABC file name.

.PARAMETER OutDir
    Output folder. Default: <ExportDir>\sheet, or MediaRoot\Sheets\<title-slug> with -AbcPath.

.PARAMETER NoPdf
    Skip the PDF.

.EXAMPLE
    pwsh -File Scripts/Export-SongSheet.ps1

.EXAMPLE
    pwsh -File Scripts/Export-SongSheet.ps1 -AbcPath every_saint_has_a_shovel_seed42.abc -LyricsPath every_saint_has_a_shovel.txt
#>
[CmdletBinding()]
param(
    [string]$ExportDir,
    [string]$AbcPath,
    [string]$LyricsPath,
    [string]$Title,
    [string]$OutDir,
    [switch]$NoPdf
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'StudioCommon.psm1') -Force

$repo = Get-StudioRepoRoot
$config = Get-StudioConfig

function Resolve-InputFile([string]$Path) {
    $candidate = Resolve-StudioPath $Path
    if (Test-Path -LiteralPath $candidate -PathType Leaf) { return (Resolve-Path -LiteralPath $candidate).Path }
    $inLyrics = Join-Path (Join-Path $repo 'Lyrics') $Path
    if (Test-Path -LiteralPath $inLyrics -PathType Leaf) { return (Resolve-Path -LiteralPath $inLyrics).Path }
    throw "File not found: $Path"
}

function Find-Tool([string]$ConfigKey, [string]$Command) {
    $configured = Resolve-StudioPath (Get-StudioConfigValue $config $ConfigKey)
    if ($configured) {
        if (-not (Test-Path -LiteralPath $configured -PathType Leaf)) { throw "$ConfigKey in studio.config.local.json points to a missing file: $configured" }
        return $configured
    }
    $cmd = Get-Command $Command -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { $cmd.Source } else { $null }
}

# ------------------------------------------------------------------ inputs
$lyricsText = $null
$measuredBpm = $null
if ($AbcPath) {
    $abcFile = Resolve-InputFile $AbcPath
    if (-not $Title) {
        $stem = [IO.Path]::GetFileNameWithoutExtension($abcFile) -replace '_seed\d+$', '' -replace '[_-]+', ' '
        $Title = (Get-Culture).TextInfo.ToTitleCase($stem.Trim())
    }
    if (-not $OutDir) { $OutDir = Join-Path (Resolve-StudioPath $config.MediaRoot) (Join-Path 'Sheets' (ConvertTo-StudioSlug $Title)) }
}
else {
    $exportsRoot = Resolve-StudioPath $config.ComfyExportsDir
    if (-not $ExportDir) {
        $latest = Get-ChildItem -LiteralPath $exportsRoot -Directory |
            Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'track_meta.json') } |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if (-not $latest) { throw "No export with a track_meta.json in $exportsRoot. Run Scripts/Export-SongStems.ps1 first, or pass -AbcPath." }
        $ExportDir = $latest.FullName
    }
    $ExportDir = (Resolve-Path -LiteralPath (Resolve-StudioPath $ExportDir)).Path
    $track = Get-Content -LiteralPath (Join-Path $ExportDir 'track_meta.json') -Raw | ConvertFrom-Json
    $sourceWav = [string]$track.source_wav
    if (-not $sourceWav) { throw "track_meta.json in $ExportDir has no source_wav, so the draft's score cannot be found. Pass -AbcPath." }
    $draftDir = Split-Path -Parent $sourceWav
    $abcFile = [IO.Path]::ChangeExtension($sourceWav, '.abc')
    if (-not (Test-Path -LiteralPath $abcFile)) { $abcFile = Join-Path $draftDir 'score.abc' }
    if (-not (Test-Path -LiteralPath $abcFile)) { throw "No score next to $sourceWav (its .abc or score.abc). Pass -AbcPath." }
    $draftMetaPath = Join-Path $draftDir 'draft_meta.json'
    if (Test-Path -LiteralPath $draftMetaPath) {
        $draftMeta = Get-Content -LiteralPath $draftMetaPath -Raw | ConvertFrom-Json
        if (-not $Title -and $draftMeta.title) { $Title = [string]$draftMeta.title }
        if ($draftMeta.lyrics) { $lyricsText = [string]$draftMeta.lyrics }
        $takeName = Split-Path -Leaf $sourceWav
        $takeInfo = @($draftMeta.takes) | Where-Object { $_.file -eq $takeName } | Select-Object -First 1
        if ($takeInfo -and $takeInfo.PSObject.Properties['measured_bpm']) { $measuredBpm = $takeInfo.measured_bpm }
    }
    if (-not $Title) { $Title = [string]$track.song_slug }
    if (-not $OutDir) { $OutDir = Join-Path $ExportDir 'sheet' }
}
if ($LyricsPath) { $lyricsText = Get-Content -LiteralPath (Resolve-InputFile $LyricsPath) -Raw }
$abcText = Get-Content -LiteralPath $abcFile -Raw
$header = Get-AbcHeader $abcText
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$OutDir = (Resolve-Path -LiteralPath $OutDir).Path

# ------------------------------------------------------------------ score parsing
# A bar is parsed into events: chord symbols (with the count of note onsets before them in the bar)
# and notes (Tied = continues the previous note, so it is not a new syllable).
$tokenPattern = '"(?<q>[^"]*)"|\{[^}]*\}|![^!]*!|\[(?<field>[A-Za-z]:[^\]]*)\]|\[(?<chord>[^\]]*)\]|(?<note>[_^=]*[A-Ga-g][,'']*[\d/]*)|(?<rest>[zx][\d/]*)|(?<mrest>[ZX]\d*)|(?<tie>-)'

function Read-AbcBar([string]$Text) {
    $events = [System.Collections.Generic.List[object]]::new()
    $notes = 0
    $tiePending = $false
    $multiRest = 0
    foreach ($m in [regex]::Matches($Text, $tokenPattern)) {
        if ($m.Groups['q'].Success) {
            $q = $m.Groups['q'].Value
            if ($q -and $q[0] -notin '^', '_', '<', '>', '@') { $events.Add([pscustomobject]@{ Kind = 'chord'; Name = $q; At = $notes }) }
        }
        elseif ($m.Groups['note'].Success -or $m.Groups['chord'].Success) {
            $events.Add([pscustomobject]@{ Kind = 'note'; Tied = $tiePending; Text = $m.Value })
            $notes++
            $tiePending = $false
        }
        elseif ($m.Groups['tie'].Success) { $tiePending = $true }
        elseif ($m.Groups['rest'].Success) { $events.Add([pscustomobject]@{ Kind = 'rest' }); $tiePending = $false }
        elseif ($m.Groups['mrest'].Success) {
            $n = $m.Value.Substring(1)
            $multiRest = if ($n) { [int]$n } else { 1 }
        }
    }
    [pscustomobject]@{ Text = $Text.Trim(); Events = $events; Notes = $notes; MultiRest = $multiRest }
}

# Sections: '% name' comments. Each 'V: Vocal' music line is one block of bars.
$sections = [System.Collections.Generic.List[object]]::new()
$headerLines = [System.Collections.Generic.List[string]]::new()
$section = $null
$voice = $null
$inBody = $false
foreach ($raw in ($abcText -split "`r?`n")) {
    $line = $raw.TrimEnd()
    if (-not $line.Trim()) { continue }
    if ($line -match '^%\s*(?<name>[A-Za-z][\w -]*)\s*$') {
        $inBody = $true
        $section = [pscustomobject]@{ Name = $Matches['name'].Trim().ToLowerInvariant(); Blocks = [System.Collections.Generic.List[object]]::new() }
        $sections.Add($section)
        continue
    }
    if ($line -match '^V:[ \t]*(?<v>[^ \t]+)') {
        if ($inBody) { $voice = $Matches['v'] }
        else { $headerLines.Add($line) }
        continue
    }
    if (-not $inBody) { $headerLines.Add($line); continue }
    if ($line -match '^[A-Za-z]:' -or $line.StartsWith('%')) { continue }
    if ($voice -ne 'Vocal') { continue }
    if (-not $section) {
        $section = [pscustomobject]@{ Name = 'intro'; Blocks = [System.Collections.Generic.List[object]]::new() }
        $sections.Add($section)
    }
    $bars = [System.Collections.Generic.List[object]]::new()
    foreach ($b in ($line -split '\|')) {
        $t = $b.Trim(' ', ':', ']', '[')
        if (-not $t) { continue }
        $bar = Read-AbcBar $t
        if ($bar.MultiRest -gt 1 -and $bar.Notes -eq 0) {
            for ($i = 0; $i -lt $bar.MultiRest; $i++) { $bars.Add((Read-AbcBar 'z16')) }
        }
        else { $bars.Add($bar) }
    }
    $section.Blocks.Add([pscustomobject]@{ Bars = $bars })
}
if (-not $sections.Count) { throw "No '% section' comments or V: Vocal lines found in $abcFile. Is it a YuE2 score?" }

# Number repeated section names (Verse 1, Verse 2, ...) and flatten each section's notes and chords.
$seen = @{}
foreach ($s in $sections) {
    $nameCount = @($sections | Where-Object Name -eq $s.Name).Count
    $seen[$s.Name] = 1 + [int]$seen[$s.Name]
    $label = (Get-Culture).TextInfo.ToTitleCase($s.Name)
    if ($nameCount -gt 1) { $label += " $($seen[$s.Name])" }
    $notes = [System.Collections.Generic.List[object]]::new()   # flat: Tied, BarIndex
    $chords = [System.Collections.Generic.List[object]]::new()  # flat: Name, NoteIndex, BarIndex
    $bars = [System.Collections.Generic.List[object]]::new()
    foreach ($blk in $s.Blocks) { foreach ($bar in $blk.Bars) { $bars.Add($bar) } }
    $barNoteStart = @()
    $restAfter = @()   # per bar: note index after the bar's last rest (-1 if the bar has no rest)
    for ($bi = 0; $bi -lt $bars.Count; $bi++) {
        $barNoteStart += $notes.Count
        $lastRestAt = -1
        foreach ($e in $bars[$bi].Events) {
            switch ($e.Kind) {
                'chord' { $chords.Add([pscustomobject]@{ Name = $e.Name; NoteIndex = $notes.Count; BarIndex = $bi }) }
                'note' { $notes.Add([pscustomobject]@{ Tied = $e.Tied; BarIndex = $bi }) }
                'rest' { $lastRestAt = $notes.Count }
            }
        }
        $restAfter += $lastRestAt
    }
    $s | Add-Member -NotePropertyMembers @{
        Label = $label; Bars = $bars; Notes = $notes; Chords = $chords; BarNoteStart = $barNoteStart; RestAfter = $restAfter
        Sung = ($notes.Count -gt 0 -and -not ($notes.Count -le 3 -and $restAfter[-1] -ge 0 -and $restAfter[-1] -le $barNoteStart[-1] -and @($notes | Where-Object BarIndex -ne ($bars.Count - 1)).Count -eq 0)); Lines = @(); NoteText = @{}; Misfits = @()
    }
}

# ------------------------------------------------------------------ lyric parsing
$lyricSections = [System.Collections.Generic.List[object]]::new()
if ($lyricsText) {
    $cur = $null
    foreach ($raw in ($lyricsText -split "`r?`n")) {
        $line = $raw.Trim()
        if (-not $line) { continue }
        if ($line -match '^\[(?<tag>[^\]]+)\]$') {
            $tag = $Matches['tag'].Trim()
            $cur = [pscustomobject]@{ Tag = $tag; Base = (($tag -split '\s+-\s+', 2)[0].Trim().ToLowerInvariant() -replace '\s*\d+$', ''); Lines = [System.Collections.Generic.List[string]]::new() }
            $lyricSections.Add($cur)
            continue
        }
        if (-not $cur) {
            $cur = [pscustomobject]@{ Tag = 'Verse'; Base = 'verse'; Lines = [System.Collections.Generic.List[string]]::new() }
            $lyricSections.Add($cur)
        }
        $cur.Lines.Add($line)
    }
}

function Split-WordSyllables([string]$Word) {
    # Simple English split: one piece per vowel group (as Get-SyllableCount counts them), breaking
    # V-CV before a single consonant and VC-CV inside a cluster; a final consonant+le stays together.
    $n = Get-SyllableCount $Word
    $letters = $Word.ToLowerInvariant()
    $groups = @([regex]::Matches($letters, '[aeiouy]+') | Where-Object { $_.Index -gt 0 -or $_.Value -ne 'y' -or $letters.Length -eq 1 })
    if ($n -le 1 -or $groups.Count -lt 2) { return , @($Word) }
    $groups = @($groups | Select-Object -First $n)
    $cuts = @()
    for ($g = 0; $g -lt $groups.Count - 1; $g++) {
        $endOfVowel = $groups[$g].Index + $groups[$g].Length
        $nextVowel = $groups[$g + 1].Index
        $cluster = $nextVowel - $endOfVowel
        $cut = if ($cluster -le 1) { $endOfVowel } else { $endOfVowel + 1 }
        if ($g -eq $groups.Count - 2 -and $letters -match '[^aeiouy]le$' -and $nextVowel -eq $letters.Length - 1) { $cut = $letters.Length - 3 }
        if ($letters.Substring($cut, [math]::Min(2, $letters.Length - $cut)) -in 'ng', 'ck', 'th', 'sh', 'ch', 'gh' -and $cluster -eq 2) { $cut += 2 }
        if ($cut -le 0 -or $cut -ge $Word.Length -or ($cuts.Count -and $cut -le $cuts[-1])) { continue }
        $cuts += $cut
    }
    $pieces = @(); $from = 0
    foreach ($c in $cuts) { $pieces += $Word.Substring($from, $c - $from); $from = $c }
    $pieces += $Word.Substring($from)
    , $pieces
}

function Get-LineSyllables([string]$Line) {
    # Returns syllables in order: Text, WordIndex, EndsWord.
    $out = [System.Collections.Generic.List[object]]::new()
    $words = @($Line -split '\s+' | Where-Object { $_ })
    for ($w = 0; $w -lt $words.Count; $w++) {
        $word = $words[$w]
        $core = [regex]::Match($word, "[A-Za-z][A-Za-z']*")
        $pieces = @(if ($core.Success) {
            $parts = Split-WordSyllables $core.Value
            $parts[0] = $word.Substring(0, $core.Index) + $parts[0]
            $parts[-1] = $parts[-1] + $word.Substring($core.Index + $core.Length)
            $parts
        }
        else { $word })
        for ($p = 0; $p -lt $pieces.Count; $p++) {
            $out.Add([pscustomobject]@{ Text = $pieces[$p]; WordIndex = $w; EndsWord = ($p -eq $pieces.Count - 1) })
        }
    }
    , $out
}

# ------------------------------------------------------------------ pair sung sections with lyric sections
$sung = @($sections | Where-Object Sung)
$warnings = [System.Collections.Generic.List[string]]::new()
$pairing = 'none'
$lyricFor = @()   # one lyric block (Tag, Base, Lines) per sung score section
$extraLyrics = @()
$namesMatch = $lyricSections.Count -eq $sung.Count -and -not @(for ($k = 0; $k -lt $sung.Count; $k++) { if ($sung[$k].Name -ne $lyricSections[$k].Base) { $k } }).Count
if ($lyricSections.Count -and ($namesMatch -or -not $sung.Count)) {
    # The planner kept the lyric's sections: pair them in order.
    $pairing = 'sections'
    $lyricFor = @($lyricSections | Select-Object -First $sung.Count)
}
elseif ($lyricSections.Count) {
    # The planner grouped the lyric its own way (merged a verse and pre-chorus, split a section, or
    # put a pickup into an interlude). Assign runs of lyric lines, in order, to the sung sections so
    # each section's syllables come closest to its note count, preferring cuts at the lyric's own
    # section boundaries. Dynamic programming over (section, line) keeps the order and uses every line.
    $pairing = 'notes'
    $flat = @(foreach ($ls in $lyricSections) { for ($i = 0; $i -lt $ls.Lines.Count; $i++) {
        [pscustomobject]@{ Text = $ls.Lines[$i]; Syl = (Get-LineSyllables $ls.Lines[$i]).Count; Tag = $ls.Tag; Base = $ls.Base; SectionStart = ($i -eq 0) } } })
    $nL = $flat.Count; $nS = $sung.Count
    $slots = @($sung | ForEach-Object { $s = $_; @(for ($n = 0; $n -lt $s.Notes.Count; $n++) { if (-not $s.Notes[$n].Tied -or $n -eq 0) { $n } }).Count })
    $prefix = @(0); foreach ($f in $flat) { $prefix += $prefix[-1] + $f.Syl }
    # Syllables' worth: a cut inside a lyric section must fit that much better. YuE2 scores often run
    # 5-15 notes over or under a section's syllables (melismas, repeats), so a low penalty slid each
    # chorus's first line into the section before it (Applause for the Villain, 2026-12-04).
    $CutPenalty = 24
    $inf = [double]::MaxValue
    $cost = New-Object 'double[,]' ($nS + 1), ($nL + 1)
    $from = New-Object 'int[,]' ($nS + 1), ($nL + 1)
    for ($k = 0; $k -le $nS; $k++) { for ($j = 0; $j -le $nL; $j++) { $cost[$k, $j] = $inf } }
    $cost[0, 0] = 0
    for ($k = 1; $k -le $nS; $k++) {
        for ($j = 0; $j -le $nL; $j++) {
            # Every section but the last must end on a cut; cuts inside a lyric section cost extra.
            $cut = if ($j -eq $nL -or $j -eq 0 -or $flat[$j].SectionStart) { 0 } else { $CutPenalty }
            if ($k -eq $nS -and $j -ne $nL) { continue }
            for ($i = 0; $i -le $j; $i++) {
                if ($cost[($k - 1), $i] -eq $inf) { continue }
                $c = $cost[($k - 1), $i] + [math]::Abs($slots[$k - 1] - ($prefix[$j] - $prefix[$i])) + $cut
                if ($c -lt $cost[$k, $j]) { $cost[$k, $j] = $c; $from[$k, $j] = $i }
            }
        }
    }
    $bounds = @(); $j = $nL
    for ($k = $nS; $k -ge 1; $k--) { $i = $from[$k, $j]; $bounds = , @($i, $j) + $bounds; $j = $i }
    $lyricFor = @(for ($k = 0; $k -lt $nS; $k++) {
        $run = @(if ($bounds[$k][1] -gt $bounds[$k][0]) { $flat[$bounds[$k][0]..($bounds[$k][1] - 1)] })
        $tags = @($run | ForEach-Object Tag | Select-Object -Unique)
        [pscustomobject]@{ Tag = ($tags -join ' + '); Base = $(if ($run.Count) { $run[0].Base } else { '' }); Lines = [string[]]@($run | ForEach-Object Text) }
    })
    $warnings.Add("The score groups the lyric differently ($($sung.Count) sung sections: $(($sung | ForEach-Object Label) -join ', '); the lyric has $($lyricSections.Count): $(($lyricSections | ForEach-Object { $_.Tag }) -join ', ')). Lines were assigned to sections by matching syllables to notes: check the section starts by ear.")
}
for ($k = 0; $k -lt $lyricFor.Count; $k++) {
    $s = $sung[$k]; $ls = $lyricFor[$k]
    if (-not $ls.Lines.Count) { continue }
    $nLines = $ls.Lines.Count
    $nBars = $s.Bars.Count
    $lines = @()
    for ($i = 0; $i -lt $nLines; $i++) {
        $b0 = [math]::Floor($i * $nBars / $nLines)
        $b1 = [math]::Floor(($i + 1) * $nBars / $nLines)
        $syl = Get-LineSyllables $ls.Lines[$i]
        $start = if ($b0 -lt $nBars) { $s.BarNoteStart[$b0] } else { $s.Notes.Count }
        $end = if ($b1 -lt $nBars) { $s.BarNoteStart[$b1] } else { $s.Notes.Count }
        $lines += [pscustomobject]@{ Text = $ls.Lines[$i]; Syllables = $syl; FirstBar = $b0; LastBar = $b1 - 1; Start = $start; End = $end }
    }
    # Pickups: notes after the last rest of a line's last bar may open the next line.
    for ($i = 0; $i -lt $lines.Count - 1; $i++) {
        $L = $lines[$i]; $N = $lines[$i + 1]
        if ($L.LastBar -lt $L.FirstBar) { continue }
        $restAt = $s.RestAfter[$L.LastBar]
        if ($restAt -lt 0 -or $restAt -le $L.Start -or $restAt -ge $L.End) { continue }
        $moved = $L.End - $restAt
        if ($moved -gt 3) { continue }
        # Judged on this line alone: the next line passes on its own pickup in turn.
        $before = [math]::Abs(($L.End - $L.Start) - $L.Syllables.Count)
        $after = [math]::Abs(($restAt - $L.Start) - $L.Syllables.Count)
        if ($after -lt $before) { $L.End = $restAt; $N.Start = $restAt }
    }
    # A closing pickup (notes after the last rest of the section) leads into the next section.
    $lastLine = $lines[-1]; $closing = $s.RestAfter[-1]
    if ($closing -gt $lastLine.Start -and $closing -lt $lastLine.End -and $closing -ge $s.BarNoteStart[-1] -and ($lastLine.End - $closing) -le 3) { $lastLine.End = $closing }
    # Lay syllables on notes. Tied continuations hold the syllable before them.
    foreach ($L in $lines) {
        $slots = @()
        for ($n = $L.Start; $n -lt $L.End; $n++) { if (-not $s.Notes[$n].Tied -or $n -eq $L.Start) { $slots += $n } }
        $syl = $L.Syllables
        $L | Add-Member -NotePropertyMembers @{ SyllableAt = @{}; Fit = "$($slots.Count) notes, $($syl.Count) syllables" }
        if ($slots.Count -ne $syl.Count) { $s.Misfits += "$($s.Label): `"$($L.Text)`" ($($L.Fit))" }
        if (-not $slots.Count) { continue }
        for ($j = 0; $j -lt $syl.Count; $j++) {
            $slot = [math]::Min($j, $slots.Count - 1)
            $L.SyllableAt[$j] = $slots[$slot]
            $token = $syl[$j].Text -replace '[_*~\\|-]', ''
            $sep = if ($syl[$j].EndsWord) { ' ' } else { '-' }
            if ($s.NoteText.ContainsKey($slots[$slot])) {
                $prev = $s.NoteText[$slots[$slot]]
                $s.NoteText[$slots[$slot]] = @{ Text = $prev.Text + $(if ($prev.Sep -eq ' ') { '~' } else { '' }) + $token; Sep = $sep }
            }
            else { $s.NoteText[$slots[$slot]] = @{ Text = $token; Sep = $sep } }
        }
        # Spare notes hold the syllable before them.
        for ($n = $L.Start; $n -lt $L.End; $n++) { if (-not $s.NoteText.ContainsKey($n)) { $s.NoteText[$n] = @{ Text = '_'; Sep = ' ' } } }
    }
    # Notes outside every line (a closing pickup into the next section) get no syllable.
    for ($n = 0; $n -lt $s.Notes.Count; $n++) { if (-not $s.NoteText.ContainsKey($n)) { $s.NoteText[$n] = @{ Text = '*'; Sep = ' ' } } }
    $s.Lines = $lines
    $s | Add-Member -NotePropertyName LyricTag -NotePropertyValue $ls.Tag
}
if ($pairing -eq 'sections') { for ($k = $sung.Count; $k -lt $lyricSections.Count; $k++) { $extraLyrics += $lyricSections[$k] } }

# ------------------------------------------------------------------ chord chart
$shapes = [ordered]@{
    'C' = 'x32010'; 'Cm' = 'x35543'; 'C7' = 'x32310'; 'D' = 'xx0232'; 'Dm' = 'xx0231'; 'D7' = 'xx0212'; 'E' = '022100'; 'Em' = '022000'; 'E7' = '020100'
    'F' = '133211'; 'Fm' = '133111'; 'F7' = '131211'; 'G' = '320003'; 'Gm' = '355333'; 'G7' = '320001'; 'A' = 'x02220'; 'Am' = 'x02210'; 'A7' = 'x02020'
    'B' = 'x24442'; 'Bm' = 'x24432'; 'B7' = 'x21202'; 'Bb' = 'x13331'; 'Bbm' = 'x13321'; 'Eb' = 'x68886'; 'Ebm' = 'x68876'; 'Ab' = '466544'; 'Abm' = '466444'
    'F#' = '244322'; 'F#m' = '244222'; 'C#m' = 'x46654'; 'G#m' = '466444'; 'Dsus4' = 'xx0233'; 'Asus4' = 'x02230'; 'Esus4' = '022200'; 'Am7' = 'x02010'; 'Dm7' = 'xx0211'; 'Em7' = '022030'
}

function Get-BarGrid($s) {
    $current = $null
    $cells = foreach ($bi in 0..($s.Bars.Count - 1)) {
        $names = @($s.Chords | Where-Object BarIndex -eq $bi | ForEach-Object Name)
        if ($names.Count) { $current = $names[-1]; ($names | Select-Object -Unique) -join ' ' } elseif ($current) { $current } else { '-' }
    }
    '| ' + ($cells -join ' | ') + ' |'
}

$chordNames = @($sections | ForEach-Object { $_.Chords } | ForEach-Object Name | Select-Object -Unique)
$sb = [System.Text.StringBuilder]::new()
$tempoText = if ($header.QuarterBpm) { "$($header.QuarterBpm) BPM in the score" } else { 'no tempo in the score' }
if ($measuredBpm) { $tempoText += ", $measuredBpm measured on the take" }
[void]$sb.AppendLine($Title.ToUpperInvariant())
[void]$sb.AppendLine('Chord chart')
[void]$sb.AppendLine()
[void]$sb.AppendLine("Key: $(if ($header.KeyName) { $header.KeyName } else { $header.Key })    Meter: $($header.Meter)    Tempo: $tempoText")
[void]$sb.AppendLine("Order: $(($sections | ForEach-Object Label) -join ' - ')")
[void]$sb.AppendLine()
[void]$sb.AppendLine('Chords (guitar, low E to high e; x = not played, 0 = open):')
foreach ($c in $chordNames) {
    $shape = if ($shapes.Contains($c)) { $shapes[$c] } else { '(not in the shape table)' }
    [void]$sb.AppendLine(('  {0,-7} {1}' -f $c, $shape))
}
[void]$sb.AppendLine()
[void]$sb.AppendLine("Source: $([IO.Path]::GetFileName($abcFile)), the ABC score YuE2 rendered from. The take does not follow")
[void]$sb.AppendLine('it exactly: check by ear. Chords are placed over the syllable sung when they change, which')
[void]$sb.AppendLine('is approximate; the bar grid under each section is exact to the score.')

foreach ($s in $sections) {
    [void]$sb.AppendLine()
    $bars = $s.Bars.Count
    if (-not $s.Sung -or -not $s.Lines.Count) {
        $what = if ($s.Sung) { 'sung, no lyric paired' } else { 'instrumental' }
        [void]$sb.AppendLine("[$($s.Label)]  $bars bars, $what")
        [void]$sb.AppendLine((Get-BarGrid $s))
        continue
    }
    [void]$sb.AppendLine("[$($s.Label)]  $bars bars")
    $current = $null
    foreach ($ch in $s.Chords) { if ($ch.NoteIndex -le $s.Lines[0].Start) { $current = $ch.Name } }
    foreach ($L in $s.Lines) {
        $words = @($L.Text -split '\s+' | Where-Object { $_ })
        $starts = @(); $col = 0
        foreach ($w in $words) { $starts += $col; $col += $w.Length + 1 }
        $marks = @{}
        if ($current) { $marks[0] = $current }
        foreach ($ch in $s.Chords) {
            if ($ch.NoteIndex -le $L.Start -or $ch.NoteIndex -ge $L.End) {
                if ($ch.NoteIndex -le $L.Start) { $current = $ch.Name; $marks[0] = $ch.Name }
                continue
            }
            if ($ch.Name -eq $current) { continue }
            $current = $ch.Name
            $sylIndex = @($L.SyllableAt.GetEnumerator() | Where-Object { $_.Value -ge $ch.NoteIndex } | Sort-Object Value, Key | Select-Object -First 1)
            $column = if ($sylIndex.Count) { $starts[$L.Syllables[$sylIndex[0].Key].WordIndex] } else { $col }
            while ($marks.ContainsKey($column)) { $column++ }
            $marks[$column] = $ch.Name
        }
        $chordLine = ''
        foreach ($m in ($marks.GetEnumerator() | Sort-Object Key)) {
            $pad = [math]::Max($m.Key, $(if ($chordLine.Length) { $chordLine.Length + 1 } else { 0 }))
            $chordLine = $chordLine.PadRight($pad) + $m.Value
        }
        [void]$sb.AppendLine($chordLine)
        [void]$sb.AppendLine($L.Text)
    }
    [void]$sb.AppendLine("Bars: $(Get-BarGrid $s)")
}
foreach ($ls in $extraLyrics) {
    [void]$sb.AppendLine()
    [void]$sb.AppendLine("[$($ls.Tag)]  in the lyric but not in the score")
    foreach ($l in $ls.Lines) { [void]$sb.AppendLine($l) }
}
$misfits = @($sections | ForEach-Object { $_.Misfits })
if ($warnings.Count -or $misfits.Count) {
    [void]$sb.AppendLine()
    [void]$sb.AppendLine('Check these (notes and syllables do not match one to one):')
    foreach ($w in $warnings) { [void]$sb.AppendLine("  - $w") }
    foreach ($m in $misfits) { [void]$sb.AppendLine("  - $m") }
}
$chartPath = Join-Path $OutDir 'chord_chart.txt'
[IO.File]::WriteAllText($chartPath, $sb.ToString(), [Text.UTF8Encoding]::new($false))

# ------------------------------------------------------------------ lead sheet (ABC)
$abc = [System.Text.StringBuilder]::new()
[void]$abc.AppendLine('X:1')
[void]$abc.AppendLine("T:$Title")
[void]$abc.AppendLine('T:lead sheet from the ABC score')
foreach ($h in $headerLines) { if ($h -match '^(M|L|Q):') { [void]$abc.AppendLine($h) } }
[void]$abc.AppendLine('%%gchordfont Helvetica-Bold 13')
[void]$abc.AppendLine('%%vocalfont Times-Roman 12')
[void]$abc.AppendLine('%%partsfont Helvetica-Bold 12')
[void]$abc.AppendLine('%%partsbox 1')
[void]$abc.AppendLine('%%text Melody and chords as written in the ABC score; the take may differ. Lyric placement is automatic: check by ear.')
[void]$abc.AppendLine("K:$($header.Key)")
foreach ($s in $sections) {
    [void]$abc.AppendLine("P:$($s.Label)")
    $noteIndex = 0
    foreach ($blk in $s.Blocks) {
        $music = ($blk.Bars | ForEach-Object Text) -join '|'
        [void]$abc.AppendLine("$music|")
        $count = [int]($blk.Bars | Measure-Object -Property Notes -Sum).Sum
        if ($s.Lines.Count -and $count) {
            $w = ''
            for ($n = $noteIndex; $n -lt $noteIndex + $count; $n++) {
                $t = if ($s.NoteText.ContainsKey($n)) { $s.NoteText[$n] } else { @{ Text = '*'; Sep = ' ' } }
                $w += $t.Text + $t.Sep
            }
            [void]$abc.AppendLine("w: $($w.TrimEnd())")
        }
        $noteIndex += $count
    }
}
$leadAbc = Join-Path $OutDir 'lead_sheet.abc'
[IO.File]::WriteAllText($leadAbc, $abc.ToString(), [Text.UTF8Encoding]::new($false))

# ------------------------------------------------------------------ engrave, print, MIDI
$made = [ordered]@{ chord_chart = $chartPath; lead_sheet_abc = $leadAbc }
$abcm2ps = Find-Tool 'AbcM2psExe' 'abcm2ps'
if ($abcm2ps) {
    $xhtml = Join-Path $OutDir 'lead_sheet.xhtml'
    foreach ($old in $xhtml, (Join-Path $OutDir 'lead_sheet.pdf')) { Remove-Item -LiteralPath $old -ErrorAction SilentlyContinue }
    $log = & $abcm2ps -X -O $xhtml $leadAbc 2>&1
    if ($LASTEXITCODE -ne 0 -and -not (Test-Path -LiteralPath $xhtml)) { throw "abcm2ps failed:`n$($log -join "`n")" }
    $abcWarnings = @($log | Where-Object { "$_" -match 'warning|error' -and "$_" -notmatch 'underfull' })
    if ($abcWarnings.Count) { Write-Host "abcm2ps: $($abcWarnings.Count) warning(s), for example: $($abcWarnings[0])" -ForegroundColor Yellow }
    # abcm2ps pages are exactly one Letter page (816 x 1056 px) with a <br/> between them, so a browser
    # spills the <br/> onto a blank sheet when printing. Page breaks replace the <br/>s.
    $page = Get-Content -LiteralPath $xhtml -Raw
    $page = $page.Replace('svg {display: block}', 'svg {display: block; break-after: page} svg:last-of-type {break-after: auto}') -replace '</svg>\s*<br\s*/>', '</svg>'
    [IO.File]::WriteAllText($xhtml, $page, [Text.UTF8Encoding]::new($false))
    $made['lead_sheet'] = $xhtml
    if (-not $NoPdf) {
        $edge = @(
            (Get-StudioConfigValue $config 'EdgeExe'),
            (Join-Path ${env:ProgramFiles(x86)} 'Microsoft\Edge\Application\msedge.exe'),
            (Join-Path $env:ProgramFiles 'Microsoft\Edge\Application\msedge.exe')
        ) | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
        if ($edge) {
            $pdf = Join-Path $OutDir 'lead_sheet.pdf'
            $profileDir = Join-Path ([IO.Path]::GetTempPath()) "studio-sheet-edge-$PID"
            $uri = ([Uri]$xhtml).AbsoluteUri
            $p = Start-Process -FilePath $edge -ArgumentList @('--headless', '--disable-gpu', "--user-data-dir=`"$profileDir`"", '--no-pdf-header-footer', "--print-to-pdf=`"$pdf`"", $uri) -PassThru -WindowStyle Hidden
            if (-not $p.WaitForExit(60000)) { $p.Kill(); Write-Host 'Edge did not finish the PDF in 60 s; skipped.' -ForegroundColor Yellow }
            Remove-Item -LiteralPath $profileDir -Recurse -Force -ErrorAction SilentlyContinue
            if (Test-Path -LiteralPath $pdf) { $made['lead_sheet_pdf'] = $pdf }
            else { Write-Host 'Edge wrote no PDF; print lead_sheet.xhtml from a browser instead.' -ForegroundColor Yellow }
        }
        else { Write-Host 'Microsoft Edge not found: no PDF. Print lead_sheet.xhtml from a browser instead.' -ForegroundColor Yellow }
    }
}
else { Write-Host 'abcm2ps not found (set AbcM2psExe or put it on PATH): no engraved lead sheet.' -ForegroundColor Yellow }

$abc2midi = Find-Tool 'Abc2MidiExe' 'abc2midi'
if ($abc2midi) {
    $mid = Join-Path $OutDir 'guide.mid'
    $guideAbc = Join-Path $OutDir 'guide.abc'
    $guideText = ($abcText -replace '(?m)^T:[ \t]*$', "T:$Title")
    [IO.File]::WriteAllText($guideAbc, $guideText, [Text.UTF8Encoding]::new($false))
    $log = & $abc2midi $guideAbc -o $mid 2>&1
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $mid)) { throw "abc2midi failed:`n$($log -join "`n")" }
    Remove-Item -LiteralPath $guideAbc
    $made['guide_midi'] = $mid
}
else { Write-Host 'abc2midi not found (set Abc2MidiExe or put it on PATH): no guide MIDI.' -ForegroundColor Yellow }

# ------------------------------------------------------------------ report
$lineCount = ($sections | ForEach-Object { $_.Lines.Count } | Measure-Object -Sum).Sum
Write-Host ''
Write-Host "$Title -> $OutDir" -ForegroundColor Cyan
Write-Host "  $($sections.Count) sections, $($sung.Count) sung; $lineCount lyric lines placed; chords: $($chordNames -join ', ')"
if ($misfits.Count) { Write-Host "  $($misfits.Count) line(s) where notes and syllables differ (listed at the end of chord_chart.txt)" -ForegroundColor Yellow }
foreach ($w in $warnings) { Write-Host "  $w" -ForegroundColor Yellow }
foreach ($k in $made.Keys) { Write-Host ("  {0,-15} {1}" -f $k, (Split-Path -Leaf $made[$k])) }
