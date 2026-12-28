# windows-weekly-cleanup

PowerShell scripts to schedule an automatic weekly disk cleanup on Windows: clears regenerable developer/browser caches, then runs DISM component cleanup on WinSxS. Runs as SYSTEM via Task Scheduler on Sundays at 3:00 AM (or next available time).

## Files

- `weekly-cleanup.ps1` - Clears caches (npm, Go, pip, uv, Playwright, Temp, Cursor, Chrome/Edge) and runs `dism /Online /Cleanup-Image /StartComponentCleanup`. Logs to `logs\cleanup-YYYYMMDD.log`.
- `register-task.ps1` - Registers the `WeeklyDiskCleanup` Scheduled Task (SYSTEM, elevated, Sundays 3:00 AM). Run from an elevated PowerShell prompt.
- `run-test.ps1` - Triggers the task now, waits for it to finish, and writes state/result plus the latest log to `test-result.txt`. Run elevated.

## Setup

Edit the `$UserRoot` path in `weekly-cleanup.ps1` (and the paths in `run-test.ps1`) to match your user folder, place the files in that user's `cleanup` folder (e.g. `C:\Users\<you>\cleanup`), then run elevated:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\register-task.ps1
```

## Manage

```powershell
Start-ScheduledTask -TaskName WeeklyDiskCleanup      # run now
Get-ScheduledTaskInfo -TaskName WeeklyDiskCleanup    # status / next run
Disable-ScheduledTask -TaskName WeeklyDiskCleanup
Unregister-ScheduledTask -TaskName WeeklyDiskCleanup -Confirm:$false
```

## Notes

- Requires Administrator for registration/status queries; the task itself runs elevated with no prompts.
- Temp and cache folders are cleared entirely (`-ErrorAction SilentlyContinue`), so files locked by running apps are skipped. Close apps beforehand if you run it manually during the day.
- `ms-playwright` is removed, so Playwright browsers will re-download on next use.
