# Reports what the attached Lenovo Smart Display is, and how LANovo sees it.
# Usage: .\check-device.ps1 [-Serial HUA0XXXXX] [-Adb C:\path\to\adb.exe]
param(
    [string]$Serial = '',
    [string]$Adb = 'adb'
)

$ErrorActionPreference = 'Stop'
$target = @()
if ($Serial) { $target = @('-s', $Serial) }

function Show([string]$label, [string]$value) {
    '{0,-22} {1}' -f $label, ($value -join ' ').Trim()
}

$status = & $Adb devices 2>&1
Write-Host '== adb devices'
$status | ForEach-Object { Write-Host "  $_" }

$props = @(
    'ro.oem.product.model',
    'ro.product.model',
    'ro.product.device',
    'ro.build.type',
    'ro.build.version.incremental',
    'ro.build.version.iot',
    'ro.boot.vbmeta.device_state',
    'ro.boot.veritymode',
    'ro.boot.slot_suffix'
)
Write-Host '== properties'
foreach ($p in $props) {
    Show $p (& $Adb @target shell getprop $p 2>&1)
}

Write-Host '== panel and touch'
Show 'fb0/modes' (& $Adb @target shell cat /sys/class/graphics/fb0/modes 2>&1)
Show 'fb0/virtual_size' (& $Adb @target shell cat /sys/class/graphics/fb0/virtual_size 2>&1)
$dmesg = & $Adb @target shell 'dmesg 2>/dev/null | grep -i "touch input parameters"' 2>&1
if ($dmesg) { Show 'goodix params' $dmesg } else { Show 'goodix params' 'not found (driver may not log it)' }

Write-Host '== LANovo'
Show 'lanovod' (& $Adb @target shell getprop init.svc.lanovod 2>&1)
Show 'lanovo_wpa' (& $Adb @target shell getprop init.svc.lanovo_wpa 2>&1)
Show 'wlan0 IPv4' (& $Adb @target shell 'ip -4 addr show wlan0 2>/dev/null | grep inet' 2>&1)
Show 'wpa state' (& $Adb @target shell 'wpa_cli -p /data/misc/wifi/sockets -i wlan0 status 2>/dev/null | grep -E "^(ssid|wpa_state)="' 2>&1)
