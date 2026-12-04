#Requires -Version 5.1
<#
.SYNOPSIS
    Installs the ComfyUI audio nodes and models the pipeline needs. Safe to re-run.

.DESCRIPTION
    Reads studio.config.local.json and installs into <ComfyUiRoot>\custom_nodes using only
    <ComfyUiPython>:

      1. YuE2 (Graph A and C): checks that ComfyUI has its native YuE2 nodes and a YuE2 checkpoint
         (nothing is installed; YuE2 is part of core ComfyUI). Then ACE-Step 1.5 (2B turbo), the fallback
         drafter: uses ComfyUI's native nodes when the build has them; otherwise clones ACE-Step-ComfyUI
         and sets up ACE-Step-1.5 with uv sync.
      2. ComfyUI-MelBandRoFormer, plus MelBandRoformer_fp32.safetensors in diffusion_models.
      3. audio-separation-nodes-comfyui (Hybrid Demucs).
      4. TTS-Audio-Suite (RVC), and records its RVC model folder as RvcModelsDir.
      5. ComfyUI-HQ-Audio (32-bit float / 24-bit WAV save node), pinned to a reviewed commit.

    Every pip install runs with a constraints file that pins the torch, torchaudio,
    torchvision and numpy versions already in ComfyUI's Python. If a pack asks for other
    versions, pip fails instead of replacing them. The script checks the pins again at the end.

    Existing clones are left alone unless -Update is given. Downloaded models are checked
    against Hugging Face's size and SHA-256.

.PARAMETER Update
    Run 'git pull --ff-only' on node packs that are already cloned (packs pinned to a commit stay put).

.PARAMETER SkipModelDownload
    Do not download model weights.

.EXAMPLE
    pwsh -File Scripts/Install-ComfyAudioStack.ps1
#>
[CmdletBinding()]
param(
    [switch]$Update,
    [switch]$SkipModelDownload
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'StudioCommon.psm1') -Force

$script:Warnings = [System.Collections.Generic.List[string]]::new()

function Write-Step { param([string]$Text) Write-Host "`n==> $Text" -ForegroundColor Cyan }
function Write-Detail { param([string]$Text) Write-Host "    $Text" }
function Write-StepWarning {
    param([string]$Text)
    $script:Warnings.Add($Text)
    Write-Host "    WARNING: $Text" -ForegroundColor Yellow
}

function Get-NormalizedRepoUrl {
    param([string]$Url)
    if (-not $Url) { return '' }
    $Url.Trim().TrimEnd('/') -replace '\.git$', '' | ForEach-Object { $_.ToLowerInvariant() }
}

function Get-PinnedPackages {
    # torch / torchaudio / torchvision / numpy exactly as installed, in pip constraint syntax.
    $freeze = & $script:Python -m pip freeze --all --disable-pip-version-check 2>$null
    if ($LASTEXITCODE -ne 0) { throw 'pip freeze failed in ComfyUI Python.' }
    @($freeze | Where-Object { $_ -match '^(torch|torchaudio|torchvision|numpy)==' } | Sort-Object)
}

function Install-NodePack {
    # -Commit pins the pack to a reviewed commit: it is checked out detached and never moved by -Update.
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string]$Url,
        [string]$Commit
    )
    $dir = Join-Path $script:CustomNodes $Name
    if (Test-Path -LiteralPath $dir) {
        if (-not (Test-Path -LiteralPath (Join-Path $dir '.git'))) {
            throw "$dir exists but is not a git clone. Move it aside and re-run."
        }
        $origin = (& git -C $dir remote get-url origin 2>$null)
        if ((Get-NormalizedRepoUrl $origin) -ne (Get-NormalizedRepoUrl $Url)) {
            throw "$dir is a clone of '$origin', expected '$Url'. Move it aside and re-run."
        }
        if ($Update -and -not $Commit) {
            Invoke-NativeCommand git @('-C', $dir, 'pull', '--ff-only')
        }
        elseif ($Update) {
            Write-Detail "Pinned to $($Commit.Substring(0, 7)); -Update does not move it."
        }
    }
    else {
        Invoke-NativeCommand git @('clone', '--quiet', $Url, $dir)
    }

    if ($Commit) {
        $head = (& git -C $dir rev-parse HEAD).Trim()
        if ($head -ne $Commit) {
            if (& git -C $dir status --porcelain) {
                throw "$dir has local changes; cannot move it to pinned commit $Commit."
            }
            $null = & git -C $dir cat-file -e "$Commit^{commit}" 2>$null
            if ($LASTEXITCODE -ne 0) { Invoke-NativeCommand git @('-C', $dir, 'fetch', '--quiet', 'origin') }
            Invoke-NativeCommand git @('-C', $dir, '-c', 'advice.detachedHead=false', 'checkout', '--quiet', '--detach', $Commit)
        }
    }
    Write-Detail ("At {0} ({1})" -f (& git -C $dir log -1 --format='%h %s'), $dir)

    $req = Join-Path $dir 'requirements.txt'
    if (Test-Path -LiteralPath $req) {
        Write-Detail 'Installing requirements.txt with torch/torchaudio/torchvision/numpy pinned'
        Invoke-NativeCommand $script:Python @('-m', 'pip', 'install', '--disable-pip-version-check',
            '-r', $req, '-c', $script:Constraints)
    }
    else {
        Write-Detail 'No requirements.txt'
    }
}

function Find-Uv {
    # uv on PATH, else the copy bundled next to ComfyUI's base interpreter (Comfy Desktop ships one).
    $cmd = Get-Command uv -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { return $cmd.Source }
    $venvCfg = Join-Path (Split-Path -Parent (Split-Path -Parent $script:Python)) 'pyvenv.cfg'
    if (Test-Path -LiteralPath $venvCfg) {
        $m = Select-String -LiteralPath $venvCfg -Pattern '^\s*home\s*=\s*(.+)$' | Select-Object -First 1
        if ($m) {
            $venvHome = $m.Matches[0].Groups[1].Value.Trim()
            foreach ($candidate in (Join-Path $venvHome 'uv.exe'), (Join-Path $venvHome 'Scripts\uv.exe')) {
                if (Test-Path -LiteralPath $candidate) { return $candidate }
            }
        }
    }
    $null
}

function Save-HuggingFaceFile {
    # Downloads one file from a Hugging Face model repo, verifying size and SHA-256. Skips if present.
    param(
        [Parameter(Mandatory)][string]$Repo,
        [Parameter(Mandatory)][string]$File,
        [Parameter(Mandatory)][string]$DestinationDir
    )
    $dest = Join-Path $DestinationDir $File
    $listing = Invoke-RestMethod -Uri "https://huggingface.co/api/models/$Repo/tree/main" -TimeoutSec 60
    $meta = $listing | Where-Object { $_.path -eq $File } | Select-Object -First 1
    if (-not $meta) { throw "$File is not listed in huggingface.co/$Repo." }
    $size = [int64]$meta.size
    $sha256 = if ($meta.PSObject.Properties['lfs'] -and $meta.lfs) { $meta.lfs.oid } else { $null }

    if ((Test-Path -LiteralPath $dest) -and (Get-Item -LiteralPath $dest).Length -eq $size) {
        Write-Detail "Already present: $dest"
        return
    }

    New-Item -ItemType Directory -Force -Path $DestinationDir | Out-Null
    $partial = "$dest.partial"
    $havePartial = (Test-Path -LiteralPath $partial) -and (Get-Item -LiteralPath $partial).Length -eq $size
    if (-not $havePartial) {
        $curl = Join-Path $env:SystemRoot 'System32\curl.exe'
        Write-Detail ("Downloading {0} ({1:N0} MB) from huggingface.co/{2}" -f $File, ($size / 1MB), $Repo)
        Invoke-NativeCommand $curl @('-L', '--fail', '--retry', '3', '-C', '-', '-o', $partial,
            "https://huggingface.co/$Repo/resolve/main/$File")
    }

    $actual = (Get-Item -LiteralPath $partial).Length
    if ($actual -ne $size) { throw "Size mismatch for ${File}: got $actual bytes, expected $size. Re-run to resume." }
    if ($sha256) {
        Write-Detail 'Verifying SHA-256'
        $hash = (Get-FileHash -LiteralPath $partial -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($hash -ne $sha256) {
            Remove-Item -LiteralPath $partial -Force
            throw "SHA-256 mismatch for $File (got $hash, expected $sha256). The partial file was deleted."
        }
    }
    Move-Item -LiteralPath $partial -Destination $dest -Force
    Write-Detail "Saved $dest"
}

# ------------------------------------------------------------------ preflight
Write-Step 'Preflight'
$config = Get-StudioConfig
$script:ComfyRoot = Resolve-StudioPath $config.ComfyUiRoot
$script:Python = Resolve-StudioPath $config.ComfyUiPython
$script:CustomNodes = Join-Path $script:ComfyRoot 'custom_nodes'
$modelsDir = Get-ComfyModelsDir $config

if (-not $script:ComfyRoot -or -not (Test-Path -LiteralPath (Join-Path $script:ComfyRoot 'main.py'))) {
    throw "ComfyUiRoot does not contain main.py: $($config.ComfyUiRoot)"
}
if (-not $script:Python -or -not (Test-Path -LiteralPath $script:Python -PathType Leaf)) {
    throw "ComfyUiPython not found: $($config.ComfyUiPython)"
}
if (-not (Get-Command git -CommandType Application -ErrorAction SilentlyContinue)) {
    throw 'git is not on PATH.'
}

# Guard: only ever install into ComfyUI's own interpreter, never a global Python.
$prefix = (& $script:Python -c 'import sys; print(sys.prefix)' | Out-String).Trim()
$installDir = Split-Path -Parent $script:ComfyRoot
if (-not $prefix.StartsWith($installDir, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw "ComfyUiPython's environment ($prefix) is outside the ComfyUI install ($installDir). Point ComfyUiPython at ComfyUI's venv or embedded python.exe."
}
Write-Detail "ComfyUI:       $script:ComfyRoot"
Write-Detail "Python env:    $prefix"
Write-Detail "Models folder: $modelsDir"

$pinsBefore = Get-PinnedPackages
if (-not ($pinsBefore -match '^torch==')) {
    throw 'torch is not installed as a pinned version in ComfyUI Python, so it cannot be protected. Fix the ComfyUI install first.'
}
$script:Constraints = Join-Path ([System.IO.Path]::GetTempPath()) "studio-constraints-$PID.txt"
$pinsBefore | Set-Content -LiteralPath $script:Constraints -Encoding ascii
Write-Detail ('Pinned: ' + ($pinsBefore -join ', '))

try {
    # -------------------------------------------------------------- 1. YuE2 (core ComfyUI nodes)
    Write-Step 'YuE2 (native ComfyUI nodes, no custom pack)'
    $nativeYue = Select-String -Path (Join-Path $script:ComfyRoot 'comfy_extras\*.py') -SimpleMatch 'YuE2GenerateMusic' -List -ErrorAction SilentlyContinue
    if ($nativeYue) {
        Write-Detail "Native YuE2 nodes found ($(Split-Path -Leaf $nativeYue.Path))."
    }
    else {
        Write-StepWarning 'This ComfyUI build has no native YuE2 nodes (comfy_extras\nodes_yue2.py). Update ComfyUI; do not install a custom YuE2 pack (see Docs/DECISIONS.md).'
    }
    # ComfyUI looks for checkpoints in the shared models folder and in the install's own models folder.
    $yueDirs = @($modelsDir, (Join-Path $script:ComfyRoot 'models')) | Select-Object -Unique | Where-Object { Test-Path -LiteralPath $_ }
    $yueFiles = @(foreach ($d in $yueDirs) { Get-ChildItem -LiteralPath (Join-Path $d 'checkpoints') -File -Filter 'yue2_*' -ErrorAction SilentlyContinue })
    foreach ($f in $yueFiles) { Write-Detail ("Checkpoint: {0} ({1:N0} MB)" -f $f.FullName, ($f.Length / 1MB)) }
    if (-not ($yueFiles | Where-Object Name -eq 'yue2_3b_int8_convrot.safetensors')) {
        Write-StepWarning 'yue2_3b_int8_convrot.safetensors not found in a checkpoints folder. Graph A defaults to it; download it from huggingface.co/Comfy-Org/YuE2 (weights: CC BY-NC 4.0).'
    }

    # -------------------------------------------------------------- 1b. ACE-Step 1.5 (fallback drafter)
    Write-Step 'ACE-Step 1.5 (2B turbo only; New-SongDraftAceStep.ps1)'
    $nativeAce = Select-String -Path (Join-Path $script:ComfyRoot 'comfy_extras\*.py') -SimpleMatch 'TextEncodeAceStepAudio1.5' -List -ErrorAction SilentlyContinue
    if ($nativeAce) {
        Write-Detail "Native ACE-Step 1.5 nodes found ($(Split-Path -Leaf $nativeAce.Path)); skipping ACE-Step-ComfyUI."
    }
    else {
        Write-Detail 'No native ACE-Step 1.5 nodes in this ComfyUI build; installing ACE-Step-ComfyUI.'
        Install-NodePack -Name 'ACE-Step-ComfyUI' -Url 'https://github.com/ace-step/ACE-Step-ComfyUI.git'

        $aceRoot = Resolve-StudioPath (Get-StudioConfigValue $config 'AceStepRoot')
        if (-not $aceRoot) { $aceRoot = Join-Path $installDir 'ACE-Step-1.5' }
        if (-not (Test-Path -LiteralPath $aceRoot)) {
            Invoke-NativeCommand git @('clone', 'https://github.com/ace-step/ACE-Step-1.5.git', $aceRoot)
        }
        $uv = Find-Uv
        if (-not $uv) { throw 'uv not found (not on PATH and not bundled with ComfyUI). Install uv and re-run.' }
        Push-Location $aceRoot
        try { Invoke-NativeCommand $uv @('sync') } finally { Pop-Location }
        Set-StudioConfigValue -Key 'AceStepRoot' -Value $aceRoot
        Write-StepWarning "ACE-Step-1.5 is set up in $aceRoot with its own uv environment. Select the 2B turbo model there; do not download xl-* (4B) checkpoints."
    }

    $aceFiles = @(Get-ChildItem -LiteralPath $modelsDir -Recurse -File -Include '*ace*step*', '*acestep*' -ErrorAction SilentlyContinue)
    foreach ($f in $aceFiles) {
        if ($f.Name -match '(?i)(^|[_\-.])xl([_\-.]|$)') {
            Write-StepWarning "4B XL checkpoint present: $($f.FullName). It does not fit the 8 GB budget; do not use it."
        }
        else {
            Write-Detail ("Checkpoint: {0} ({1:N0} MB)" -f $f.FullName.Substring($modelsDir.Length).TrimStart('\'), ($f.Length / 1MB))
        }
    }
    if (-not ($aceFiles | Where-Object { $_.Name -notmatch '(?i)(^|[_\-.])xl([_\-.]|$)' })) {
        Write-StepWarning 'No ACE-Step 1.5 2B checkpoint found under the models folder. New-SongDraftAceStep.ps1 (the fallback drafter) needs one.'
    }

    # -------------------------------------------------------------- 2. Mel-Band RoFormer
    Write-Step 'Mel-Band RoFormer (vocal isolation)'
    Install-NodePack -Name 'ComfyUI-MelBandRoFormer' -Url 'https://github.com/kijai/ComfyUI-MelBandRoFormer.git'
    if ($SkipModelDownload) {
        Write-Detail 'Skipping model download (-SkipModelDownload).'
    }
    else {
        Save-HuggingFaceFile -Repo 'Kijai/MelBandRoFormer_comfy' -File 'MelBandRoformer_fp32.safetensors' `
            -DestinationDir (Join-Path $modelsDir 'diffusion_models')
    }

    # -------------------------------------------------------------- 3. Hybrid Demucs
    Write-Step 'Hybrid Demucs (instrumental 3-stem split)'
    Install-NodePack -Name 'audio-separation-nodes-comfyui' -Url 'https://github.com/christian-byrne/audio-separation-nodes-comfyui.git'

    # -------------------------------------------------------------- 4. RVC
    Write-Step 'TTS-Audio-Suite (RVC voice conversion)'
    Install-NodePack -Name 'TTS-Audio-Suite' -Url 'https://github.com/diodiogod/TTS-Audio-Suite.git'

    # TTS-Audio-Suite lists RVC models from <first 'TTS' model path>\RVC (see
    # nodes/models/load_rvc_model_node.py and utils/models/extra_paths.py). The first 'TTS'
    # path is the default models folder, which is ComfyUiModelsDir when set. Index files
    # may sit beside each .pth or in RVC\.index.
    $rvcDir = Join-Path $modelsDir 'TTS\RVC'
    New-Item -ItemType Directory -Force -Path $rvcDir | Out-Null
    Set-StudioConfigValue -Key 'RvcModelsDir' -Value $rvcDir
    Write-Detail "RvcModelsDir = $rvcDir (written to studio.config.local.json)"

    # -------------------------------------------------------------- 5. WAV export
    Write-Step 'ComfyUI-HQ-Audio (24-bit / 32-bit float WAV save node)'
    # Pinned to the commit reviewed on 2026-11-27 (see Docs/DECISIONS.md). It has no requirements
    # file but imports soundfile, so check that ComfyUI's Python has it with WAV PCM_24 and FLOAT.
    Install-NodePack -Name 'ComfyUI-HQ-Audio' -Url 'https://github.com/yanivkarta/ComfyUI-HQ-Audio.git' `
        -Commit '58f68fa7a43f6fc78ecb2f30998146bb7b7d8c08'
    $sfProbe = "import soundfile as sf; s = set(sf.available_subtypes('WAV')); print(sf.__version__, 'PCM_24' in s and 'FLOAT' in s)"
    $sfOut = (& $script:Python -c $sfProbe 2>&1 | Out-String).Trim()
    if ($LASTEXITCODE -ne 0 -or $sfOut -notmatch 'True$') {
        throw "soundfile with WAV PCM_24/FLOAT support is missing from ComfyUI Python ($sfOut). ComfyUI-HQ-Audio needs it."
    }
    Write-Detail "soundfile $(($sfOut -split ' ')[0]) supports WAV PCM_24 and FLOAT"

    # -------------------------------------------------------------- pins unchanged?
    Write-Step 'Checking pinned packages'
    $pinsAfter = Get-PinnedPackages
    $changed = Compare-Object -ReferenceObject $pinsBefore -DifferenceObject $pinsAfter
    if ($changed) {
        throw ("Pinned packages changed during install:`n" + ($changed | ForEach-Object { "  $($_.SideIndicator) $($_.InputObject)" } | Out-String))
    }
    Write-Detail ('Unchanged: ' + ($pinsAfter -join ', '))
}
finally {
    Remove-Item -LiteralPath $script:Constraints -Force -ErrorAction SilentlyContinue
}

Write-Host ''
if ($script:Warnings.Count -gt 0) {
    Write-Host "Done with $($script:Warnings.Count) warning(s):" -ForegroundColor Yellow
    $script:Warnings | ForEach-Object { Write-Host "  - $_" -ForegroundColor Yellow }
}
else {
    Write-Host 'Done.' -ForegroundColor Green
}
Write-Host 'Restart ComfyUI to load newly installed node packs.'
