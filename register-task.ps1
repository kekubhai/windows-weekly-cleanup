#Requires -RunAsAdministrator
param(
    [string]$TaskName = 'WeeklyDiskCleanup',
    [string]$UserProfile = '',
    [string]$InstallDir = '',
    [string]$At = '3:00AM',
    [ValidateSet('Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday')]
    [string]$DaysOfWeek = 'Sunday'
)

$ErrorActionPreference = 'Stop'

$sourceScript = Join-Path $PSScriptRoot 'weekly-cleanup.ps1'
if (-not (Test-Path -LiteralPath $sourceScript -PathType Leaf)) {
    throw "weekly-cleanup.ps1 not found next to register-task.ps1 ($sourceScript)."
}

if (-not $InstallDir) { $InstallDir = Join-Path $env:ProgramFiles 'WeeklyDiskCleanup' }
$InstallDir = $InstallDir.TrimEnd('\')
if ($InstallDir -match '^[A-Za-z]:\\?$') {
    throw "Refusing to install directly into a drive root: '$InstallDir'."
}
$installedScript = Join-Path $InstallDir 'weekly-cleanup.ps1'

if (-not $UserProfile) { $UserProfile = $env:USERPROFILE }
if (-not $UserProfile -or -not (Test-Path -LiteralPath $UserProfile -PathType Container)) {
    throw "User profile folder not found: '$UserProfile'. Pass -UserProfile 'C:\Users\<name>'."
}
$UserProfile = (Resolve-Path -LiteralPath $UserProfile).Path
if ($UserProfile -match '\\system32\\config\\' -or $UserProfile -match '^[A-Za-z]:\\?$') {
    throw "Refusing to register with unusable profile path '$UserProfile'. Pass -UserProfile 'C:\Users\<name>'."
}

New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null
if ([IO.Path]::GetFullPath($sourceScript) -ne [IO.Path]::GetFullPath($installedScript)) {
    Copy-Item -LiteralPath $sourceScript -Destination $installedScript -Force
}

$reset = & icacls.exe $installedScript /reset 2>&1
if ($LASTEXITCODE -ne 0) { throw "Failed to reset permissions on '$installedScript': $reset" }
$lock = & icacls.exe $InstallDir /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' 2>&1
if ($LASTEXITCODE -ne 0) { throw "Failed to restrict permissions on '$InstallDir': $lock" }

$action = New-ScheduledTaskAction -Execute 'powershell.exe' `
    -Argument ('-NoProfile -ExecutionPolicy Bypass -File "{0}" -UserProfile "{1}"' -f $installedScript, $UserProfile)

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
Write-Output "Installed script: $installedScript (writable only by SYSTEM and Administrators)"
