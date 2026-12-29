#Requires -RunAsAdministrator
param(
    [string]$TaskName = 'WeeklyDiskCleanup',
    [string]$UserProfile = '',
    [string]$At = '3:00AM',
    [ValidateSet('Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday')]
    [string]$DaysOfWeek = 'Sunday'
)

$ErrorActionPreference = 'Stop'

$scriptPath = Join-Path $PSScriptRoot 'weekly-cleanup.ps1'
if (-not (Test-Path -LiteralPath $scriptPath -PathType Leaf)) {
    throw "weekly-cleanup.ps1 not found next to register-task.ps1 ($scriptPath)."
}

if (-not $UserProfile) { $UserProfile = $env:USERPROFILE }
if (-not $UserProfile -or -not (Test-Path -LiteralPath $UserProfile -PathType Container)) {
    throw "User profile folder not found: '$UserProfile'. Pass -UserProfile 'C:\Users\<name>'."
}
$UserProfile = (Resolve-Path -LiteralPath $UserProfile).Path
if ($UserProfile -match '\\system32\\config\\' -or $UserProfile -match '^[A-Za-z]:\\?$') {
    throw "Refusing to register with unusable profile path '$UserProfile'. Pass -UserProfile 'C:\Users\<name>'."
}

$action = New-ScheduledTaskAction -Execute 'powershell.exe' `
    -Argument ('-NoProfile -ExecutionPolicy Bypass -File "{0}" -UserProfile "{1}"' -f $scriptPath, $UserProfile)

$trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek $DaysOfWeek -At $At

$principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest

$settings = New-ScheduledTaskSettingsSet `
    -StartWhenAvailable `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -MultipleInstances IgnoreNew `
    -ExecutionTimeLimit (New-TimeSpan -Hours 2)

Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger `
    -Principal $principal -Settings $settings -Force `
    -Description 'Weekly disk cleanup: regenerable caches + WinSxS component cleanup to reclaim C: space.' | Out-Null

Get-ScheduledTask -TaskName $TaskName | Select-Object TaskName, State
