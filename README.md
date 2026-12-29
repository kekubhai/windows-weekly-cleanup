# windows-weekly-cleanup

PowerShell scripts to schedule an automatic weekly disk cleanup on Windows: clears regenerable developer/browser caches, then runs DISM component cleanup on WinSxS. Runs as SYSTEM via Task Scheduler on Sundays at 3:00 AM (or next available time).

Nothing is tied to one machine: the scripts work from the folder they live in, the default profile is your current user profile, and `register-task.ps1` writes that profile path into the scheduled task for you.

## Files

- `weekly-cleanup.ps1` - Clears caches (npm, Go, pip, uv, Playwright, Temp, Cursor, Chrome/Edge) and runs `dism /Online /Cleanup-Image /StartComponentCleanup`. Logs to `logs\cleanup-YYYYMMDD.log` next to the script.
- `register-task.ps1` - Registers the `WeeklyDiskCleanup` Scheduled Task (SYSTEM, elevated, Sundays 3:00 AM). Run from an elevated PowerShell prompt.
- `run-test.ps1` - Triggers the task now, waits for it to finish, and writes state/result plus the latest log to `test-result.txt`. Run elevated.

## Setup

Put the files in any folder (for example `C:\Tools\windows-weekly-cleanup` or your user folder), open an elevated PowerShell in that folder, then run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\register-task.ps1
```

The script detects your user profile (`$env:USERPROFILE`), passes it to the task as `-UserProfile`, and registers the task. Optional parameters:

```powershell
.\register-task.ps1 -UserProfile 'D:\Users\you'   # clean a different profile
.\register-task.ps1 -At '4:30AM' -DaysOfWeek Monday
.\register-task.ps1 -TaskName MyCleanup
```

## Run manually

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\weekly-cleanup.ps1
```

Defaults to the current user's profile. Optional parameters:

```powershell
.\weekly-cleanup.ps1 -UserProfile 'C:\Users\<name>'   # explicit profile (required when running as SYSTEM)
.\weekly-cleanup.ps1 -Drive D                          # watch/free a different drive letter in the log
.\weekly-cleanup.ps1 -LogDir 'C:\temp\cleanup-logs'    # default: logs\ next to the script
.\weekly-cleanup.ps1 -SkipDism                         # caches only, skip the WinSxS step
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
- Because the task runs as SYSTEM, the profile path cannot be auto-detected there: `register-task.ps1` passes it explicitly, and `weekly-cleanup.ps1` exits with an error if it is started as SYSTEM without a real user profile.
- Temp and cache folders are cleared entirely (`-ErrorAction SilentlyContinue`), so files locked by running apps are skipped. Close apps beforehand if you run it manually during the day.
- `ms-playwright` is removed, so Playwright browsers will re-download on next use.
- The script also clears `C:\Windows\Temp` only when it has Administrator rights.
