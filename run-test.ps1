#Requires -RunAsAdministrator
param(
    [string]$TaskName = 'WeeklyDiskCleanup',
    [string]$InstallDir = '',
    [int]$TimeoutMinutes = 40
)

$ErrorActionPreference = 'SilentlyContinue'
$result = Join-Path $PSScriptRoot 'test-result.txt'

Start-ScheduledTask -TaskName $TaskName
Start-Sleep -Seconds 2

$deadline = (Get-Date).AddMinutes($TimeoutMinutes)
do {
    Start-Sleep -Seconds 5
    $t = Get-ScheduledTask -TaskName $TaskName
} while ($t.State -eq 'Running' -and (Get-Date) -lt $deadline)

$info = Get-ScheduledTaskInfo -TaskName $TaskName
"STATE=$($t.State) LASTRESULT=$($info.LastTaskResult) LASTRUN=$($info.LastRunTime) NEXT=$($info.NextRunTime)" | Set-Content -LiteralPath $result -Encoding utf8

if (-not $InstallDir) { $InstallDir = Join-Path $env:ProgramFiles 'WeeklyDiskCleanup' }

$logCandidates = @(
    (Join-Path $InstallDir 'logs'),
    (Join-Path $PSScriptRoot 'logs')
)
$log = $null
foreach ($logDir in $logCandidates) {
    if (Test-Path -LiteralPath $logDir) {
        $log = Get-ChildItem -LiteralPath $logDir -Filter '*.log' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($log) { break }
    }
}
if ($log) {
    "LOGFILE=$($log.FullName)" | Add-Content -LiteralPath $result -Encoding utf8
    Get-Content -LiteralPath $log.FullName | Add-Content -LiteralPath $result -Encoding utf8
} else {
    "NO LOG FILE FOUND" | Add-Content -LiteralPath $result -Encoding utf8
}
