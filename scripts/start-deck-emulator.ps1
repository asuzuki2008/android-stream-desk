# Start the project AVD with a virtual back camera pointed at this PC's pairing QR.
# Close the emulator to return to PowerShell and remove the temporary camera image.
[CmdletBinding()]
param([switch]$Headless)
$ErrorActionPreference = 'Stop'
$sdk = $env:ANDROID_HOME
if (!$sdk) { $sdk = Join-Path $env:LOCALAPPDATA 'Android/Sdk' }
$emulator = Join-Path $sdk 'emulator/emulator.exe'
$adb = Join-Path $sdk 'platform-tools/adb.exe'
if ((& $adb devices) -match '^emulator-5580\s') {
    throw '専用端末 emulator-5580 が起動中です。既存の端末を使用してください。'
}
$image = Join-Path ([IO.Path]::GetTempPath()) ("deck-avd-{0}.png" -f [guid]::NewGuid())
Push-Location (Join-Path $PSScriptRoot '..')
try {
    & node scripts/emulator-camera.mjs $image
    if ($LASTEXITCODE -ne 0) { throw 'Windowsホストの起動と pnpm install を確認してください。' }
    $options = @('-avd','SmahoDeck_API36','-port','5580','-no-snapshot','-no-audio','-gpu','software',
                 '-camera-front','emulated','-camera-back',("imagefile:" + $image))
    if ($Headless) { $options += '-no-window' }
    & $emulator @options
} finally {
    if (Test-Path -LiteralPath $image) { Remove-Item -LiteralPath $image }
    Pop-Location
}
