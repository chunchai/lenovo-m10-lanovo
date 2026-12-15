# Windows helper for the Android Things fastboot/ADB USB interface (18D1:D00D).
#
# The WinUSB driver itself is installed with Zadig (https://github.com/pbatard/libwdi):
#   Options -> List All Devices -> select "Android" -> Driver "WinUSB" -> Install Driver
#
# This script then adds the device-interface GUIDs adb/fastboot enumerate
# ({F72FE0D4-...}, the Android USB class id) to the device's Device Parameters,
# and restarts the device so WinUSB registers them.
#
# Run in an elevated PowerShell.
# Usage: .\install-usb-driver.ps1 -Serial HUA0XXXXX
param(
    [Parameter(Mandatory = $true)][string]$Serial,
    [string]$Vid = '18D1',
    [string]$Pid = 'D00D'
)

$ErrorActionPreference = 'Stop'

$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Run this script from an elevated PowerShell window.'
}

$instance = "USB\VID_$Vid&PID_$Pid\$Serial"
$key = "HKLM:\SYSTEM\CurrentControlSet\Enum\USB\VID_${Vid}&PID_${Pid}\$Serial\Device Parameters"

if (-not (Test-Path $key)) {
    throw "Device key not found: $key`nIs the display connected and in fastboot mode?"
}

$existing = (Get-ItemProperty -Path $key -Name DeviceInterfaceGUIDs -ErrorAction SilentlyContinue).DeviceInterfaceGUIDs
$guids = @()
if ($existing) { $guids += $existing }
foreach ($g in @(
        '{E6C633B6-87EF-4594-9E3C-DDBC5303D0A2}',
        '{F72FE0D4-CBCB-407D-8814-9ED673D0DD6B}',
        '{A5DCBF10-6530-11D2-901F-00C04FB951ED}'
    )) {
    if ($guids -notcontains $g) { $guids += $g }
}

Set-ItemProperty -Path $key -Name DeviceInterfaceGUIDs -Value $guids -Type MultiString
Write-Host 'DeviceInterfaceGUIDs:'
$guids | ForEach-Object { Write-Host "  $_" }

Write-Host 'Restarting the device...'
pnputil /restart-device $instance
Start-Sleep -Seconds 2

Write-Host 'What the device reports now:'
Get-PnpDevice -PresentOnly |
    Where-Object { $_.InstanceId -like "*VID_${Vid}*PID_${Pid}*" } |
    Select-Object Status, Class, FriendlyName, InstanceId | Format-Table -AutoSize
