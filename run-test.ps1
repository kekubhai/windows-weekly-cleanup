$ErrorActionPreference = 'SilentlyContinue'
$result = 'C:\Users\Lenovo\cleanup\test-result.txt'

Start-ScheduledTask -TaskName 'WeeklyDiskCleanup'
Start-Sleep -Seconds 2

$deadline = (Get-Date).AddMinutes(40)
do {
    Start-Sleep -Seconds 5
    $t = Get-ScheduledTask -TaskName 'WeeklyDiskCleanup'
} while ($t.State -eq 'Running' -and (Get-Date) -lt $deadline)

$info = Get-ScheduledTaskInfo -TaskName 'WeeklyDiskCleanup'
"STATE=$($t.State) LASTRESULT=$($info.LastTaskResult) LASTRUN=$($info.LastRunTime) NEXT=$($info.NextRunTime)" | Set-Content -LiteralPath $result -Encoding utf8

$log = Get-ChildItem 'C:\Users\Lenovo\cleanup\logs\*.log' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
if ($log) {
    "LOGFILE=$($log.FullName)" | Add-Content -LiteralPath $result -Encoding utf8
    Get-Content -LiteralPath $log.FullName | Add-Content -LiteralPath $result -Encoding utf8
} else {
    "NO LOG FILE FOUND" | Add-Content -LiteralPath $result -Encoding utf8
}
