param(
    [string]$OutZip = "d:\TV_app\dist\izuko-roku.zip",
    [switch]$SkipLint
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$channelDir = Join-Path $root "roku-channel"

if (-not (Test-Path (Join-Path $channelDir "manifest"))) {
    throw "Cannot find roku-channel/manifest at $channelDir"
}

if (-not $SkipLint) {
    Write-Host "Validating BrightScript project..."
    npx --yes brighterscript --project (Join-Path $channelDir "bsconfig.json")
    if ($LASTEXITCODE -ne 0) {
        throw "BrighterScript validation failed."
    }
}

$outDir = Split-Path -Parent $OutZip
if (-not (Test-Path $outDir)) {
    New-Item -ItemType Directory -Force -Path $outDir | Out-Null
}
if (Test-Path $OutZip) {
    Remove-Item $OutZip -Force
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$zip = [System.IO.Compression.ZipFile]::Open($OutZip, [System.IO.Compression.ZipArchiveMode]::Create)
try {
    $files = Get-ChildItem -Path $channelDir -Recurse -File | Where-Object {
        $_.Name -ne "bsconfig.json" -and -not $_.FullName.Contains("\.")
    }
    foreach ($f in $files) {
        $rel = $f.FullName.Substring($channelDir.Length + 1).Replace('\', '/')
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $f.FullName, $rel, [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
    }
} finally {
    $zip.Dispose()
}

Write-Host "Packed Izuko Roku cleanly to: $OutZip"
