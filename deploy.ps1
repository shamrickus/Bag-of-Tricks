param(
    [Parameter(Mandatory = $false)]
    [Alias("WowDir", "WowPath")]
    [string]$WowLocation = "C:\Program Files (x86)\World of Warcraft",

    [Parameter(Mandatory = $false)]
    [string]$WowAddOnsDir,

    [switch]$Symlink
)

$ErrorActionPreference = "Stop"
$SourceDir = $PSScriptRoot

if ([string]::IsNullOrWhiteSpace($WowAddOnsDir)) {
    $directAddOns = Join-Path $WowLocation "Interface\AddOns"
    if (Test-Path $directAddOns) {
        $WowAddOnsDir = $directAddOns
    } else {
        $WowAddOnsDir = Join-Path $WowLocation "_forever_\Interface\AddOns"
    }
}

$TargetDir = Join-Path $WowAddOnsDir "BagOfTricks"

if (-not (Test-Path $WowAddOnsDir)) {
    Write-Error "WoW AddOns directory not found: $WowAddOnsDir`nPass -WowLocation 'D:\Path\To\World of Warcraft' (or -WowAddOnsDir 'D:\Path\To\World of Warcraft\_forever_\Interface\AddOns')"
}

if (Test-Path $TargetDir) {
    Remove-Item -Path $TargetDir -Recurse -Force
}

if ($Symlink) {
    New-Item -ItemType SymbolicLink -Path $TargetDir -Target $SourceDir | Out-Null
    Write-Host "Symlinked $TargetDir -> $SourceDir" -ForegroundColor Green
} else {
    New-Item -ItemType Directory -Path $TargetDir | Out-Null
    Copy-Item -Path (Join-Path $SourceDir "BagOfTricks.toc") -Destination $TargetDir -Force
    Copy-Item -Path (Join-Path $SourceDir "Bindings.xml") -Destination $TargetDir -Force
    Copy-Item -Path (Join-Path $SourceDir "Core.lua") -Destination $TargetDir -Force
    Copy-Item -Path (Join-Path $SourceDir "Settings.lua") -Destination $TargetDir -Force
    Copy-Item -Path (Join-Path $SourceDir "Modules") -Destination $TargetDir -Recurse -Force
    Write-Host "Copied BagOfTricks addon files to $TargetDir" -ForegroundColor Green
}
