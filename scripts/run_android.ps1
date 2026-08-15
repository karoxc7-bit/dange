# Run on MEmu / LDPlayer / Nox with a working Flutter debug session.
# These emulators crash on single-ABI or 32-bit APKs; the Gradle config now
# forces 64-bit (arm64 + x64). This script still helps reconnect ADB first.
param(
    [string]$Device = "127.0.0.1:21503",
    [ValidateSet("debug", "release")]
    [string]$Mode = "debug"
)

$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot "..")

Write-Host "Connecting ADB to MEmu ($Device)..." -ForegroundColor Cyan
adb connect $Device | Out-Host
adb -s $Device reverse tcp:8081 tcp:8081 2>$null
adb -s $Device reverse tcp:8181 tcp:8181 2>$null

Write-Host "Launching Flutter ($Mode)..." -ForegroundColor Cyan
$runArgs = @("run", "-d", $Device)
if ($Mode -eq "release") {
    $runArgs += "--release"
} else {
    $runArgs += "--debug"
}

flutter @runArgs
exit $LASTEXITCODE
