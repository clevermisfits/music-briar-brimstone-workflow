#Requires -Version 7.0
<#
.SYNOPSIS
    Static checks for the ComfyUI workflows and a privacy scan of tracked scripts. No server needed.

.DESCRIPTION
    For every Workflows\*_api.json:
      - parses as JSON
      - every class_type exists in Workflows\node_schemas.json
      - every input name is a real input of that node, and every required input is present
      - every link points at an existing node, a valid output slot, and a matching type
      - literal values fit the schema: dropdown values are allowed options (where the list was not
        stripped for privacy), numbers are within min/max, booleans are booleans

    Then scans Workflows\*.json, Scripts\*.ps1 / *.psm1, DawPrompts\*.md, Docs\*.md, README.md and
    studio.config.example.json for personal absolute paths: any drive-letter path, \Users\<name>, or
    the Windows user name.

    Exits 1 if anything fails.

.PARAMETER WorkflowDir
    Folder with the *_api.json workflows to check. Default: Workflows.

.EXAMPLE
    pwsh -File Scripts/Test-Workflows.ps1
#>
[CmdletBinding()]
param(
    [string]$WorkflowDir
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'StudioCommon.psm1') -Force

$repo = Get-StudioRepoRoot
$schemas = Get-Content -LiteralPath (Join-Path $repo 'Workflows\node_schemas.json') -Raw | ConvertFrom-Json -AsHashtable -Depth 100
$failures = [System.Collections.Generic.List[string]]::new()
$checks = 0

function Test-IsLink {
    param($Value)
    $Value -is [System.Collections.IList] -and $Value -isnot [string] -and $Value.Count -eq 2 -and
        $Value[0] -is [string] -and ($Value[1] -is [int] -or $Value[1] -is [long])
}

if (-not $WorkflowDir) { $WorkflowDir = Join-Path $repo 'Workflows' }
foreach ($file in Get-ChildItem -LiteralPath (Resolve-StudioPath $WorkflowDir) -Filter '*_api.json' | Sort-Object Name) {
    Write-Host "== $($file.Name)"
    try { $wf = Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json -AsHashtable -Depth 50 }
    catch { $failures.Add("$($file.Name): invalid JSON: $($_.Exception.Message)"); continue }
    $checks++

    foreach ($id in $wf.Keys) {
        $node = $wf[$id]
        $where = "$($file.Name) node $id"
        $class = $node['class_type']
        $schema = $schemas['nodes'][$class]
        $checks++
        if (-not $schema) { $failures.Add("${where}: class_type '$class' not in node_schemas.json"); continue }
        $where = "$where ($class)"

        $specs = [ordered]@{}
        $requiredNames = @()
        foreach ($section in 'required', 'optional') {
            if ($schema['input'].Contains($section)) {
                foreach ($k in $schema['input'][$section].Keys) { $specs[$k] = $schema['input'][$section][$k] }
                if ($section -eq 'required') { $requiredNames = @($schema['input'][$section].Keys) }
            }
        }
        $inputs = $node['inputs']
        foreach ($req in $requiredNames) {
            $checks++
            if (-not $inputs.Contains($req)) { $failures.Add("${where}: required input '$req' missing") }
        }

        foreach ($name in $inputs.Keys) {
            $checks++
            if (-not $specs.Contains($name)) { $failures.Add("${where}: '$name' is not an input of $class"); continue }
            $spec = $specs[$name]
            $value = $inputs[$name]
            $type = $spec[0]
            $opts = if ($spec.Count -gt 1 -and $spec[1] -is [System.Collections.IDictionary]) { $spec[1] } else { @{} }

            if (Test-IsLink $value) {
                $src = $wf[$value[0]]
                if (-not $src) { $failures.Add("${where}: '$name' links to missing node $($value[0])"); continue }
                $srcSchema = $schemas['nodes'][$src['class_type']]
                if (-not $srcSchema) { continue }  # unknown source class is reported on its own node
                $srcOut = @($srcSchema['output'])
                if ($value[1] -ge $srcOut.Count) { $failures.Add("${where}: '$name' links to output $($value[1]) of node $($value[0]), which has $($srcOut.Count) outputs"); continue }
                $outType = $srcOut[$value[1]]
                if ($type -is [string] -and $type -ne '*' -and $type -ne $outType) {
                    $failures.Add("${where}: '$name' expects $type but node $($value[0]) output $($value[1]) is $outType")
                }
                continue
            }

            $allowed = Find-SchemaComboValues -Schemas $schemas -ClassType $class -InputName $name
            if ($allowed.Count -gt 0) {
                if (-not ($allowed | Where-Object { "$_" -eq "$value" })) { $failures.Add("${where}: '$name' = '$value' is not one of: $($allowed -join ', ')") }
            }
            elseif ($type -in 'INT', 'FLOAT') {
                if ($value -isnot [ValueType] -or $value -is [bool]) { $failures.Add("${where}: '$name' should be a number, got '$value'"); continue }
                if ($type -eq 'INT' -and [double]$value -ne [math]::Floor([double]$value)) { $failures.Add("${where}: '$name' should be an integer, got $value") }
                if ($opts.Contains('min') -and [double]$value -lt [double]$opts['min']) { $failures.Add("${where}: '$name' = $value is below min $($opts['min'])") }
                if ($opts.Contains('max') -and [double]$value -gt [double]$opts['max']) { $failures.Add("${where}: '$name' = $value is above max $($opts['max'])") }
            }
            elseif ($type -eq 'BOOLEAN' -and $value -isnot [bool]) {
                $failures.Add("${where}: '$name' should be true/false, got '$value'")
            }
            elseif ($type -eq 'STRING' -and $value -isnot [string]) {
                $failures.Add("${where}: '$name' should be a string")
            }
        }
    }
    Write-Host "   $($wf.Count) nodes checked"
}

# ------------------------------------------------------------------ genre presets
Write-Host '== Styles/genre_presets.json'
$presetPath = Join-Path $repo 'Styles\genre_presets.json'
try {
    $catalog = Get-Content -LiteralPath $presetPath -Raw | ConvertFrom-Json -AsHashtable -Depth 20
    $checks++
    $keys = @(Find-SchemaComboValues -Schemas $schemas -ClassType 'TextEncodeAceStepAudio1.5' -InputName 'keyscale')
    $beats = @(Find-SchemaComboValues -Schemas $schemas -ClassType 'TextEncodeAceStepAudio1.5' -InputName 'timesignature')
    foreach ($name in $catalog['personas'].Keys) {
        $checks++
        if ([string]::IsNullOrWhiteSpace($catalog['personas'][$name]['style'])) { $failures.Add("persona '$name': empty style") }
    }
    foreach ($name in $catalog['presets'].Keys) {
        $p = $catalog['presets'][$name]
        $where = "preset '$name'"
        $checks += 6
        if ([string]::IsNullOrWhiteSpace($p['style'])) { $failures.Add("${where}: empty style") }
        if (-not $catalog['personas'].Contains("$($p['persona'])")) { $failures.Add("${where}: persona '$($p['persona'])' is not defined") }
        if ($keys -notcontains "$($p['key'])") { $failures.Add("${where}: key '$($p['key'])' is not an ACE-Step keyscale option") }
        $beat = ("$($p['time_signature'])" -split '/')[0].Trim()
        if ($beats -notcontains $beat) { $failures.Add("${where}: time signature '$($p['time_signature'])' ($beat beats per bar) is not supported") }
        $lo, $hi = $p['bpm_range']
        if (-not ($p['bpm'] -ge 10 -and $p['bpm'] -le 300 -and $lo -le $p['bpm'] -and $p['bpm'] -le $hi)) { $failures.Add("${where}: bpm $($p['bpm']) outside 10-300 or its bpm_range $lo-$hi") }
        if (-not ($p['syllables_per_sec'] -ge 1 -and $p['syllables_per_sec'] -le 8)) { $failures.Add("${where}: syllables_per_sec $($p['syllables_per_sec']) outside 1-8") }
        $caption = (@($p['style'], $catalog['personas']["$($p['persona'])"]['style'], $p['production']) | Where-Object { $_ }) -join ' '
        if ($caption.Length -gt 512) { $failures.Add("${where}: caption with its persona is $($caption.Length) characters (ACE-Step's limit is 512)") }
    }
    Write-Host "   $($catalog['presets'].Count) presets, $($catalog['personas'].Count) personas checked"
}
catch { $failures.Add("genre_presets.json: $($_.Exception.Message)") }

# ------------------------------------------------------------------ privacy scan
Write-Host '== privacy scan'
# CLAUDE.md is the user's own brief and names the repo path on purpose, so it is not scanned.
$scanFiles = @(Get-ChildItem -LiteralPath (Join-Path $repo 'Workflows') -Filter '*.json') +
             @(Get-ChildItem -LiteralPath (Join-Path $repo 'Scripts') -Include '*.ps1', '*.psm1' -File -Recurse) +
             @(Get-ChildItem -LiteralPath (Join-Path $repo 'DawPrompts'), (Join-Path $repo 'Docs') -Filter '*.md' -File -ErrorAction SilentlyContinue) +
             @(Get-Item -LiteralPath (Join-Path $repo 'README.md'), (Join-Path $repo 'studio.config.example.json'))
$patterns = @('(?<![A-Za-z])[A-Za-z]:\\', '\\Users\\[^\\<%$]')
if ($env:USERNAME) { $patterns += [regex]::Escape($env:USERNAME) }
foreach ($f in $scanFiles) {
    $checks++
    foreach ($p in $patterns) {
        foreach ($m in @(Select-String -LiteralPath $f.FullName -Pattern $p)) {
            $failures.Add("$($f.Name):$($m.LineNumber): personal/absolute path: $($m.Line.Trim())")
        }
    }
}
Write-Host "   $($scanFiles.Count) files scanned"

Write-Host ''
if ($failures.Count -gt 0) {
    $failures | ForEach-Object { Write-Host "FAIL $_" -ForegroundColor Red }
    Write-Host "$($failures.Count) problem(s) in $checks checks." -ForegroundColor Red
    exit 1
}
Write-Host "All $checks checks passed." -ForegroundColor Green
exit 0
