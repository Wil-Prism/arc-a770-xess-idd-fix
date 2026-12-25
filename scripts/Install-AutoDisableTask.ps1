#Requires -RunAsAdministrator
<#
    Install a SYSTEM scheduled task that keeps virtual display adapters off.
    This preserves ordinary UU/ToDesk remote control of physical displays;
    only the optional virtual-display feature conflicts with XeSS.
#>
[CmdletBinding()]
param(
    [string]$TaskName = 'XeSS_DisableVirtualDisplays',
    [int]$RepeatMinutes = 5
)

$ErrorActionPreference = 'Stop'
$script = (Resolve-Path (Join-Path $PSScriptRoot 'Disable-VirtualDisplays.ps1')).Path
$action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File "{0}" -Quiet' -f $script)
$atStartup = New-ScheduledTaskTrigger -AtStartup
$atLogon = New-ScheduledTaskTrigger -AtLogOn
$repeat = New-ScheduledTaskTrigger -Once -At ((Get-Date).AddMinutes(1)) -RepetitionInterval (New-TimeSpan -Minutes $RepeatMinutes)
$principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -MultipleInstances IgnoreNew

Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger @($atStartup, $atLogon, $repeat) -Principal $principal -Settings $settings -Force | Out-Null
Enable-ScheduledTask -TaskName $TaskName | Out-Null
Start-ScheduledTask -TaskName $TaskName
Write-Host ("Installed and started scheduled task '{0}'." -f $TaskName)
