#Requires -Version 7.0
<#
.SYNOPSIS
    Builds or previews the Faircamp static catalog and verifies GitHub Pages size limits for the Briar & Brimstone catalog.

.DESCRIPTION
    Runs the Faircamp CLI against <FaircampCatalogDir> (staged by Scripts/New-ReleasePackage.ps1 -StageFaircamp),
    writes the static site to <FaircampBuildDir>, adds a .nojekyll marker (and a CNAME file only when
    FaircampSiteUrl is a dedicated subdomain rather than a subpath like clevermisfits.com/briar-brimstone/), and checks
    that total site size (< 950 MB) and individual files (< 95 MB) fit comfortably inside GitHub Pages limits.

    With -SyncDeployDir, mirrors the verified build into FaircampDeployDir (your local GitHub Pages repo clone
    or /music subfolder). In accordance with repo rules, it never runs git commit or git push automatically.

.PARAMETER Preview
    Run Faircamp's local preview server (--preview) instead of a static production build.

.PARAMETER ThemingWidget
    With -Preview, open Faircamp's interactive color/theme picker (--theming-widget).

.PARAMETER SyncDeployDir
    Mirror the verified static build into FaircampDeployDir (or -DeployDir).

.PARAMETER DeployDir
    Override FaircampDeployDir from studio.config.local.json.

.EXAMPLE
    pwsh -File Scripts/Build-FaircampSite.ps1 -Preview

.EXAMPLE
    pwsh -File Scripts/Build-FaircampSite.ps1 -SyncDeployDir
#>
[CmdletBinding()]
param(
    [string]$CatalogDir,
    [string]$BuildDir,
    [string]$DeployDir,
    [switch]$Preview,
    [switch]$ThemingWidget,
    [switch]$SyncDeployDir
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'StudioCommon.psm1') -Force

$config = Get-StudioConfig
$mediaRoot = Resolve-StudioPath $config.MediaRoot

if (-not $CatalogDir) { $CatalogDir = Resolve-StudioPath (Get-StudioConfigValue $config 'FaircampCatalogDir') }
if (-not $CatalogDir) { $CatalogDir = Join-Path $mediaRoot 'FaircampCatalog' }
if (-not (Test-Path -LiteralPath (Join-Path $CatalogDir 'catalog.eno'))) {
    throw "No catalog.eno found in $CatalogDir. Stage at least one song first with Scripts/New-ReleasePackage.ps1 -StageFaircamp."
}

if (-not $BuildDir) { $BuildDir = Resolve-StudioPath (Get-StudioConfigValue $config 'FaircampBuildDir') }
if (-not $BuildDir) { $BuildDir = Join-Path $mediaRoot 'FaircampBuild' }

# Locate faircamp CLI
$fcExe = Resolve-StudioPath (Get-StudioConfigValue $config 'FaircampExe')
if (-not $fcExe) {
    $cmd = Get-Command faircamp -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { $fcExe = $cmd.Source }
}
if (-not $fcExe -or -not (Test-Path -LiteralPath $fcExe -PathType Leaf)) {
    throw ("Faircamp CLI not found. Download the Windows build from https://simonrepp.com/faircamp/ and either " +
           "add it to PATH or set 'FaircampExe' in studio.config.local.json.")
}

if ($Preview) {
    $args = @('--catalog-dir', $CatalogDir, '--preview')
    if ($ThemingWidget) { $args += '--theming-widget' }
    Write-Host "Starting Faircamp live preview from $CatalogDir..." -ForegroundColor Cyan
    Invoke-NativeCommand -FilePath $fcExe -ArgumentList $args
    exit 0
}

New-Item -ItemType Directory -Force -Path $BuildDir | Out-Null
Write-Host "Building Faircamp static site..." -ForegroundColor Cyan
Write-Host "  Catalog : $CatalogDir"
Write-Host "  Output  : $BuildDir"
Invoke-NativeCommand -FilePath $fcExe -ArgumentList @('--catalog-dir', $CatalogDir, '--build-dir', $BuildDir)

# GitHub Pages markers: always write .nojekyll; write CNAME only when hosted at a root/subdomain (path == '/').
$noJekyll = Join-Path $BuildDir '.nojekyll'
[System.IO.File]::WriteAllText($noJekyll, '', [System.Text.UTF8Encoding]::new($false))

$siteUrl = Get-StudioConfigValue $config 'FaircampSiteUrl'
if (-not [string]::IsNullOrWhiteSpace($siteUrl)) {
    $uri = [System.Uri]$siteUrl
    if ($uri.AbsolutePath -eq '/' -and $uri.Host -and $uri.Host -notlike '*.github.io') {
        [System.IO.File]::WriteAllText((Join-Path $BuildDir 'CNAME'), $uri.Host + "`n", [System.Text.UTF8Encoding]::new($false))
        Write-Host "  CNAME   : $($uri.Host) (root/subdomain mode)"
    }
}

# GitHub Pages size & single-file budget check
$builtFiles = @(Get-ChildItem -LiteralPath $BuildDir -Recurse -File)
if ($builtFiles.Count -eq 0) { throw "Faircamp finished but $BuildDir contains no files." }

$totalBytes = ($builtFiles | Measure-Object -Property Length -Sum).Sum
$maxFile    = $builtFiles | Sort-Object Length -Descending | Select-Object -First 1
$totalMb    = [math]::Round($totalBytes / 1MB, 2)
$maxFileMb  = [math]::Round($maxFile.Length / 1MB, 2)

Write-Host ("  Size    : {0} MB across {1} files (largest: {2} at {3} MB)" -f $totalMb, $builtFiles.Count, $maxFile.Name, $maxFileMb)
if ($maxFileMb -gt 95.0) {
    throw "File '$($maxFile.FullName)' is $maxFileMb MB (GitHub hard limit is 100 MB). Keep release_downloads to opus/mp3 and use external PurchaseUrl links for lossless WAV/FLAC bundles."
}
if ($totalMb -gt 950.0) {
    throw "Total Faircamp build is $totalMb MB (GitHub Pages limit is 1 GB). Host older archives externally or remove large download formats."
}

if ($SyncDeployDir) {
    if (-not $DeployDir) { $DeployDir = Resolve-StudioPath (Get-StudioConfigValue $config 'FaircampDeployDir') }
    if (-not $DeployDir) {
        throw "Set 'FaircampDeployDir' in studio.config.local.json (or pass -DeployDir) to mirror into your local GitHub Pages checkout."
    }
    $resolvedBuild  = [IO.Path]::GetFullPath($BuildDir).TrimEnd('\')
    $resolvedDeploy = [IO.Path]::GetFullPath($DeployDir).TrimEnd('\')
    $gitDir = Join-Path $resolvedDeploy '.git'
    $hasGit = Test-Path -LiteralPath $gitDir

    New-Item -ItemType Directory -Force -Path $resolvedDeploy | Out-Null
    # Mirror build into DeployDir while preserving any .git folder inside DeployDir (when DeployDir is a dedicated 'music' repo).
    $roboArgs = @($resolvedBuild, $resolvedDeploy, '/MIR', '/NFL', '/NDL', '/NJH', '/NJS', '/NP')
    if ($hasGit) { $roboArgs += @('/XD', '.git') }
    & robocopy @roboArgs | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed (exit $LASTEXITCODE) syncing $resolvedBuild -> $resolvedDeploy" }

    Write-Host ''
    Write-Host "Synced static build -> $resolvedDeploy" -ForegroundColor Green
    Write-Host 'Next: cd into your GitHub Pages repo, inspect `git status`, and commit/push when ready.'
}
else {
    Write-Host ''
    Write-Host "Build ready at $BuildDir" -ForegroundColor Green
}
