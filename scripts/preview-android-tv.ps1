param(
    [switch]$Rebuild,
    [switch]$RemoteOnly
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
$emulator = "$env:LOCALAPPDATA\Android\Sdk\emulator\emulator.exe"
$apk = Join-Path $root "android-tv\app\build\outputs\apk\debug\app-debug.apk"
$remoteScript = Join-Path $PSScriptRoot "tv_remote_simulator.py"

if ($Rebuild) {
    Push-Location (Join-Path $root "android-tv")
    try {
        .\gradlew.bat assembleDebug --no-daemon
        if ($LASTEXITCODE -ne 0) { throw "Gradle build failed" }
    } finally {
        Pop-Location
    }
}

$devices = & $adb devices
$hasDevice = ($devices | Select-String "device$").Count -gt 0

if (-not $RemoteOnly -and -not $hasDevice) {
    Write-Host "Starting Android TV Emulator (izuko_tv_avd)..."
    Start-Process -FilePath $emulator -ArgumentList "-avd", "izuko_tv_avd", "-no-snapshot-save", "-gpu", "auto"
    & $adb wait-for-device
    for ($i = 0; $i -lt 45; $i++) {
        $b = (& $adb shell getprop sys.boot_completed 2>$null)
        if ($b -and $b.Trim() -eq "1") { break }
        Start-Sleep -Seconds 1
    }
}

if (Test-Path $apk) {
    Write-Host "Ensuring HCT TV APK is installed & launched..."
    & $adb install -r -t $apk | Out-Null
    & $adb shell am start -n "com.izuko.tv/.MainActivity" | Out-Null
}

Write-Host "Launching HCT TV Desktop Preview & Remote Simulator..."
Start-Process -FilePath "pythonw.exe" -ArgumentList $remoteScript
