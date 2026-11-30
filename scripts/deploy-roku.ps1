param(
    [Parameter(Mandatory = $true)]
    [string]$RokuIp,

    [Parameter(Mandatory = $true)]
    [string]$Password,

    [string]$Username = "rokudev"
)

$ErrorActionPreference = "Stop"
$packScript = Join-Path $PSScriptRoot "pack-roku.ps1"
$zipPath = "d:\TV_app\dist\izuko-roku.zip"

& $packScript -OutZip $zipPath

Write-Host "Launching Home key to clear any active channel..."
try {
    Invoke-WebRequest -Method Post -Uri "http://${RokuIp}:8060/keypress/Home" -UseBasicParsing -TimeoutSec 3 | Out-Null
} catch {}

Write-Host "Uploading $zipPath to Sharp TX-LJ222K ($RokuIp)..."
$curlOut = & curl.exe --silent --show-error --digest -u "${Username}:${Password}" `
    -F "mysubmit=Install" `
    -F "archive=@${zipPath}" `
    "http://${RokuIp}/plugin_install"

if ($curlOut -match "Install Success" -or $curlOut -match "Identical") {
    Write-Host "Success! Izuko Roku is installed and launching on $RokuIp."
} else {
    Write-Host $curlOut
    throw "Roku sideload may have failed. Check IP, Developer Mode password, and Roku screen."
}
