param(
    [Parameter(Mandatory = $false)]
    [string]$Version,

    [Parameter(Mandatory = $false)]
    [string]$OutputDir
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$AddonName = "BagOfTricks"
$SourceDir = $PSScriptRoot
$TocPath = Join-Path $SourceDir "$AddonName.toc"

if (-not (Test-Path $TocPath)) {
    Write-Error "TOC file not found: $TocPath"
}

$tocLines = Get-Content -Path $TocPath

if ([string]::IsNullOrWhiteSpace($Version)) {
    foreach ($line in $tocLines) {
        if ($line -match '^\s*##\s*Version:\s*(.+?)\s*$') {
            $Version = $Matches[1]
            break
        }
    }
    if ([string]::IsNullOrWhiteSpace($Version)) {
        $Version = "0.0.0"
    }
}

if ([string]::IsNullOrWhiteSpace($OutputDir)) {
    $OutputDir = Join-Path $SourceDir "dist"
}

# Collect runtime files directly from the .toc plus root manifest/bindings/readme.
# This ensures dev files (deploy.ps1, release.ps1, AGENTS.md, tests/, dist/) are never bundled.
$relativeFiles = New-Object System.Collections.Generic.List[string]
$relativeFiles.Add("$AddonName.toc")

if (Test-Path (Join-Path $SourceDir "Bindings.xml")) {
    $relativeFiles.Add("Bindings.xml")
}
if (Test-Path (Join-Path $SourceDir "README.md")) {
    $relativeFiles.Add("README.md")
}

foreach ($line in $tocLines) {
    $trimmed = $line.Trim()
    if ($trimmed -eq "" -or $trimmed.StartsWith("#")) {
        continue
    }
    $fullPath = Join-Path $SourceDir $trimmed
    if (-not (Test-Path $fullPath)) {
        Write-Error "File listed in $AddonName.toc not found: $trimmed"
    }
    if (-not $relativeFiles.Contains($trimmed)) {
        $relativeFiles.Add($trimmed)
    }
}

# Stage into a clean temporary directory with top-level BagOfTricks/ folder
# so extracting the zip into Interface\AddOns\ works out of the box.
if (-not (Test-Path $OutputDir)) {
    New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
}

$stagingRoot = Join-Path $OutputDir "_staging"
$stagingAddonDir = Join-Path $stagingRoot $AddonName

if (Test-Path $stagingRoot) {
    Remove-Item -Path $stagingRoot -Recurse -Force
}
New-Item -ItemType Directory -Path $stagingAddonDir -Force | Out-Null

try {
    foreach ($rel in $relativeFiles) {
        $src = Join-Path $SourceDir $rel
        $dst = Join-Path $stagingAddonDir $rel
        $dstParent = Split-Path -Path $dst -Parent
        if (-not (Test-Path $dstParent)) {
            New-Item -ItemType Directory -Path $dstParent -Force | Out-Null
        }
        Copy-Item -Path $src -Destination $dst -Force
    }

    # Sanity check: ensure no accidental local machine paths leaked into staged files
    $stagedFiles = Get-ChildItem -Path $stagingAddonDir -Recurse -File
    $leakPattern = '(?i)(C:\\Users\\|[D-Z]:\\(?!Games\\|Path\\)|/Users/|/home/)'
    $leaks = Select-String -Path $stagedFiles.FullName -Pattern $leakPattern
    if ($leaks) {
        $leakSummary = ($leaks | ForEach-Object { "  $($_.Filename):$($_.LineNumber): $($_.Line.Trim())" }) -join "`n"
        Write-Error "Potential local machine path detected in staged release files:`n$leakSummary"
    }

    $zipName = "$AddonName-v$Version.zip"
    $zipPath = Join-Path $OutputDir $zipName
    if (Test-Path $zipPath) {
        Remove-Item -Path $zipPath -Force
    }

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [System.IO.Compression.ZipFile]::CreateFromDirectory(
        $stagingRoot,
        $zipPath,
        [System.IO.Compression.CompressionLevel]::Optimal,
        $false
    )

    $zipInfo = Get-Item -Path $zipPath
    Write-Host "Created release bundle: $zipPath ($([math]::Round($zipInfo.Length / 1KB, 1)) KB)" -ForegroundColor Green
    Write-Host "Bundled $($relativeFiles.Count) files:" -ForegroundColor Cyan
    foreach ($rel in $relativeFiles) {
        Write-Host "  $AddonName\$rel"
    }
} finally {
    if (Test-Path $stagingRoot) {
        Remove-Item -Path $stagingRoot -Recurse -Force
    }
}
