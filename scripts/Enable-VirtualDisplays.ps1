#Requires -RunAsAdministrator
<#
    Roll back Disable-VirtualDisplays.ps1. Enables only known virtual display
    device names; never changes the Intel GPU or any physical display.
#>
[CmdletBinding()]
param(
    [switch]$Quiet
)

$ErrorActionPreference = 'Continue'
$namePattern = 'GameViewer Virtual Display Adapter|Todesk Virtual Display Adapter|Virtual Display Driver'
$devices = @(Get-PnpDevice -Class Display -ErrorAction SilentlyContinue |
    Where-Object {
        $_.InstanceId -like 'ROOT\DISPLAY\*' -and
        $_.FriendlyName -match $namePattern -and
        $_.Status -ne 'OK'
    })

foreach ($d in $devices) {
    try {
        Enable-PnpDevice -InstanceId $d.InstanceId -Confirm:$false -ErrorAction Stop
        if (-not $Quiet) { Write-Host ("ENABLED {0} | {1}" -f $d.InstanceId, $d.FriendlyName) }
    } catch {
        Write-Warning ("FAILED {0} | {1}: {2}" -f $d.InstanceId, $d.FriendlyName, $_.Exception.Message)
    }
}

if (-not $Quiet) { Write-Host 'Rollback requested. Restart Windows before relying on the virtual displays.' }
exit 0

