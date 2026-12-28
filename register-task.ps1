$ErrorActionPreference = 'Stop'

$scriptPath = 'C:\Users\Lenovo\cleanup\weekly-cleanup.ps1'
$taskName   = 'WeeklyDiskCleanup'

$action = New-ScheduledTaskAction -Execute 'powershell.exe' `
    -Argument ('-NoProfile -ExecutionPolicy Bypass -File "{0}"' -f $scriptPath)

$trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At '3:00AM'

$principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest

$settings = New-ScheduledTaskSettingsSet `
    -StartWhenAvailable `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -MultipleInstances IgnoreNew `
    -ExecutionTimeLimit (New-TimeSpan -Hours 2)

Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger `
    -Principal $principal -Settings $settings -Force `
    -Description 'Weekly disk cleanup: regenerable caches + WinSxS component cleanup to reclaim C: space.' | Out-Null

Get-ScheduledTask -TaskName $taskName | Select-Object TaskName, State
