# windows-weekly-cleanup

PowerShell scripts to schedule an automatic weekly disk cleanup on Windows: clears regenerable developer/browser caches, then runs DISM component cleanup on WinSxS. Runs as SYSTEM via Task Scheduler on Sundays at 3:00 AM (or next available time).

Nothing is tied to one machine, and the installed script lives in a protected folder so a standard user cannot tamper with code that runs as SYSTEM.

## Files

- `weekly-cleanup.ps1` - Clears caches (npm, Go, pip, uv, Playwright, Temp, Cursor, Chrome/Edge) and runs `dism /Online /Cleanup-Image /StartComponentCleanup`. Logs to `logs\cleanup-YYYYMMDD.log` next to the script.
- `register-task.ps1` - The installer: copies `weekly-cleanup.ps1` to `C:\Program Files\WeeklyDiskCleanup`, restricts that folder to SYSTEM and Administrators only, and registers the `WeeklyDiskCleanup` Scheduled Task (SYSTEM, elevated, Sundays 3:00 AM, runs the copied script). Run from an elevated PowerShell prompt.
- `run-test.ps1` - Triggers the task now, waits for it to finish, and writes state/result plus the latest log to `test-result.txt`. Run elevated.

## Setup

The repo folder can be anywhere. Open an elevated PowerShell in that folder and run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\register-task.ps1
```

The installer does three things:

1. Copies `weekly-cleanup.ps1` to `C:\Program Files\WeeklyDiskCleanup\weekly-cleanup.ps1` (override with `-InstallDir <path>`).
2. Removes inherited permissions on that folder and grants full control only to SYSTEM and Administrators (via `icacls`), so standard users cannot modify what the SYSTEM task runs.
3. Detects your user profile (`$env:USERPROFILE`), passes it to the task as `-UserProfile`, and registers the task to run the copy under `C:\Program Files`.

Optional parameters:

```powershell
.\register-task.ps1 -UserProfile 'D:\Users\you'   # clean a different profile
.\register-task.ps1 -InstallDir 'C:\Tools\WeeklyDiskCleanup'
.\register-task.ps1 -At '4:30AM' -DaysOfWeek Monday
.\register-task.ps1 -TaskName MyCleanup
```

To update, re-run `register-task.ps1` elevated from the updated repo; it overwrites the installed copy and re-applies the permissions.

## Run manually

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\weekly-cleanup.ps1
```

This runs the repo copy directly as you. Defaults to your profile. Optional parameters:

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
Remove-Item 'C:\Program Files\WeeklyDiskCleanup' -Recurse -Force   # only after unregistering
```

The task's logs are in `C:\Program Files\WeeklyDiskCleanup\logs\cleanup-YYYYMMDD.log` (readable by Administrators; `run-test.ps1` picks them up).

## Notes

- Requires Administrator for registration/status queries; the task itself runs SYSTEM with no prompts.
- Because the task runs as SYSTEM, the profile path cannot be auto-detected there: `register-task.ps1` passes it explicitly, and `weekly-cleanup.ps1` exits with an error if it is started as SYSTEM without a real user profile.
- Temp and cache folders are cleared entirely (`-ErrorAction SilentlyContinue`), so files locked by running apps are skipped. Close apps beforehand if you run it manually during the day.
- `ms-playwright` is removed, so Playwright browsers will re-download on next use.
- The script also clears `C:\Windows\Temp` only when it has Administrator rights.
- Keep the install folder outside any standard user's writable folders; the installer's permission lock protects the copied script even if you pass a custom `-InstallDir`.
