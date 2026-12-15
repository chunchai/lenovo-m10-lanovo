# Flashes the SD-X501F (Lenovo Smart Display M10) rooted Android Things 8.1
# slot A package over fastboot.
#
# The device must be in fastboot mode, bootloader unlocked, AVB unlocked.
# Images are verified against the package's manifest.json before anything is written.
#
# Usage:
#   .\flash-sdx501f.ps1 -ImageDir 'C:\RTK_AI\sdx501f\pkg\SD-X501F-5459842-Android8.1-root-slot-A'
param(
    [Parameter(Mandatory = $true)][string]$ImageDir,
    [string]$Fastboot = 'fastboot',
    [switch]$NoReboot
)

$ErrorActionPreference = 'Stop'

$partitions = @(
    'boot_a', 'system_a', 'vendor_a', 'vbmeta_a', 'modem_a', 'bluetooth_a', 'dsp_a',
    'oem_a', 'aboot_a', 'cmnlib_a', 'devcfg_a', 'rpm_a', 'sbl1_a', 'tz_a'
)

$manifestPath = Join-Path $ImageDir 'manifest.json'
if (-not (Test-Path $manifestPath)) { throw "manifest.json not found in $ImageDir" }
$manifest = Get-Content $manifestPath -Raw | ConvertFrom-Json

Write-Host '== verifying images'
foreach ($name in $partitions) {
    $file = Join-Path $ImageDir "$name.img"
    if (-not (Test-Path $file)) { throw "missing image: $file" }
    $meta = $manifest.$name
    if (-not $meta) { throw "manifest has no entry for $name" }

    $bytes = (Get-Item $file).Length
    if ($bytes -ne [int64]$meta.bytes) { throw "$name size mismatch: $bytes != $($meta.bytes)" }

    $hash = (Get-FileHash $file -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($hash -ne $meta.sha256) { throw "$name hash mismatch" }
    Write-Host ("  {0,-12} ok" -f $name)
}

Write-Host '== device'
& $Fastboot devices
if ($LASTEXITCODE -ne 0) { throw 'fastboot could not list a device' }
$unlocked = & $Fastboot getvar unlocked 2>&1
if ($unlocked -notmatch 'yes') { throw "bootloader is not unlocked: $unlocked" }
$avb = & $Fastboot getvar avb-locked 2>&1
if ($avb -notmatch 'avb-locked: 0') { throw "AVB is not unlocked: $avb" }

Write-Host '== flashing slot A'
foreach ($name in $partitions) {
    $file = Join-Path $ImageDir "$name.img"
    Write-Host "  $name"
    & $Fastboot flash $name $file
    if ($LASTEXITCODE -ne 0) { throw "failed to flash $name" }
}

Write-Host '== selecting slot A'
& $Fastboot set_active a
if ($LASTEXITCODE -ne 0) { throw 'set_active a failed' }

if (-not $NoReboot) {
    Write-Host '== rebooting'
    & $Fastboot reboot
}

Write-Host 'Done. Verify with: adb shell "dmesg | grep touch input parameters"'
