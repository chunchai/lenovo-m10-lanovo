# AVB + bootloader unlock for Android Things devices using the public
# Android Things Unlocker (ATBU) challenge-response API.
#
# The device must be in fastboot mode and AVB-locked.
# This wipes user data. Run it only on a device you own.
#
# Usage: .\unlock-atbu.ps1 [-Fastboot C:\path\to\fastboot.exe] [-Api https://android-things-unlocker.vercel.app]
param(
    [string]$Fastboot = 'fastboot',
    [string]$Api = 'https://android-things-unlocker.vercel.app',
    [string]$WorkDir = (Join-Path $env:TEMP 'atbu-unlock')
)

$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force $WorkDir | Out-Null
$challenge = Join-Path $WorkDir 'challenge.bin'
$credential = Join-Path $WorkDir 'unlock_credential.bin'

Write-Host '== device'
& $Fastboot devices
if ($LASTEXITCODE -ne 0) { throw 'fastboot could not list a device' }

$state = & $Fastboot getvar at-vboot-state 2>&1
$state | Where-Object { $_ -match 'avb-locked|bootloader-locked' } | ForEach-Object { Write-Host "  $_" }
if ($state -match 'avb-locked=0') {
    Write-Host 'AVB is already unlocked; skipping the challenge-response step.'
} else {
    Write-Host '== requesting challenge'
    & $Fastboot oem at-get-vboot-unlock-challenge
    if ($LASTEXITCODE -ne 0) { throw 'the bootloader refused the unlock challenge' }

    & $Fastboot get_staged $challenge
    if ($LASTEXITCODE -ne 0) { throw 'could not read the staged challenge' }

    Write-Host '== asking ATBU for a signed credential'
    $body = [IO.File]::ReadAllBytes($challenge)
    $response = Invoke-WebRequest -Uri "$Api/api/v1/unlock_challenge" -Method Post `
        -Body $body -ContentType 'application/octet-stream' -TimeoutSec 60
    Write-Host "  credential set: $($response.Headers['X-Matched-Credential-Set'])"
    [IO.File]::WriteAllBytes($credential, $response.RawContentStream.ToArray())

    Write-Host '== staging and unlocking AVB'
    & $Fastboot stage $credential
    if ($LASTEXITCODE -ne 0) { throw 'could not stage the credential' }
    & $Fastboot oem at-unlock-vboot
    if ($LASTEXITCODE -ne 0) { throw 'the bootloader refused at-unlock-vboot' }
}

Write-Host '== unlocking the bootloader'
& $Fastboot flashing unlock
& $Fastboot reboot-bootloader
Start-Sleep -Seconds 8

Write-Host '== resulting state'
& $Fastboot getvar unlocked
& $Fastboot getvar avb-locked
Write-Host 'Expected: unlocked: yes and avb-locked: 0'
