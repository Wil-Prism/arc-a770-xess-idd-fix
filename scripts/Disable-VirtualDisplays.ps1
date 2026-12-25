#Requires -RunAsAdministrator
<#
    Disable every enabled non-physical display adapter under ROOT\DISPLAY\.
    Fixes XeSS initialization failure (XESS_RESULT_ERROR_UNSUPPORTED_DRIVER)
    caused by Indirect Display Drivers such as GameViewer/UU, ToDesk, or
    Microsoft Remote Display.

    Does not touch the Intel GPU, GPU driver, games, anti-cheat, remote-control
    services, or credentials. Reversible with Enable-VirtualDisplays.ps1.
#>
[CmdletBinding()]
param(
    [switch]$Quiet
)

$ErrorActionPreference = 'Continue'
$log = Join-Path $PSScriptRoot 'disable-virtual-displays.log'
$devices = @(Get-PnpDevice -Class Display -ErrorAction SilentlyContinue |
    Where-Object { $_.InstanceId -like 'ROOT\DISPLAY\*' -and $_.Status -eq 'OK' })

if ($devices.Count -eq 0) {
    if (-not $Quiet) { Write-Host 'No active virtual display adapters.' }
    exit 0
}

$failed = 0
foreach ($d in $devices) {
    $line = ''
    try {
        Disable-PnpDevice -InstanceId $d.InstanceId -Confirm:$false -ErrorAction Stop
        $line = "{0} DISABLED {1} | {2}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $d.InstanceId, $d.FriendlyName
        if (-not $Quiet) { Write-Host $line }
    } catch {
        $failed++
        $line = "{0} FAILED   {1} | {2} | {3}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $d.InstanceId, $d.FriendlyName, $_.Exception.Message
        Write-Warning $line
    }
    Add-Content -LiteralPath $log -Value $line -Encoding utf8
}

if ($failed -gt 0) { exit 1 }
exit 0

