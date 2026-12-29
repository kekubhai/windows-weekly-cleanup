param(
    [string]$UserProfile = '',
    [string]$Drive = 'C',
    [string]$LogDir = '',
    [switch]$SkipDism
)

$ErrorActionPreference = 'SilentlyContinue'

$who = [Security.Principal.WindowsIdentity]::GetCurrent().Name
$isSystemAccount = ($who -in @('NT AUTHORITY\SYSTEM', 'NT AUTHORITY\LOCAL SERVICE', 'NT AUTHORITY\NETWORK SERVICE')) -or $who.EndsWith('$')

if (-not $UserProfile) { $UserProfile = $env:USERPROFILE }
$resolvedProfile = $null
if ($UserProfile -and (Test-Path -LiteralPath $UserProfile -PathType Container)) {
    $resolvedProfile = (Resolve-Path -LiteralPath $UserProfile).Path
}

if (-not $resolvedProfile -or $resolvedProfile -match '\\system32\\config\\' -or $resolvedProfile -match '^[A-Za-z]:\\?$') {
    [Console]::Error.WriteLine("weekly-cleanup: no usable user profile (got '$UserProfile', running as $who). Pass -UserProfile 'C:\Users\<name>' or re-run register-task.ps1.")
    exit 1
}

$UserRoot = $resolvedProfile.TrimEnd('\')
$driveName = $Drive.TrimEnd('\', ':')
$driveLabel = "${driveName}:"

if (-not $LogDir) { $LogDir = Join-Path $PSScriptRoot 'logs' }
New-Item -ItemType Directory -Path $LogDir -Force | Out-Null
$Log = Join-Path $LogDir ("cleanup-{0}.log" -f (Get-Date -Format 'yyyyMMdd'))

function Log($m) {
    $line = "[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m
    Add-Content -LiteralPath $Log -Value $line
}

function Get-FreeGB {
    $d = Get-PSDrive -Name $driveName
    if ($null -eq $d -or $null -eq $d.Free) { return 0 }
    [math]::Round($d.Free / 1GB, 2)
}

function Clear-Cache($path) {
    if (Test-Path -LiteralPath $path) {
        $before = (Get-ChildItem -LiteralPath $path -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
        Get-ChildItem -LiteralPath $path -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
        $after = (Get-ChildItem -LiteralPath $path -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
        Log ("{0,7:N0} MB freed  {1}" -f (($before - $after) / 1MB), $path)
    }
}

$isAdmin = $false
try {
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
} catch { $isAdmin = $false }

$startFree = Get-FreeGB
Log "===== Weekly cleanup started ($driveLabel free before: $startFree GB) ====="

$tempPaths = @("$UserRoot\AppData\Local\Temp")
if ($isAdmin) { $tempPaths += "$env:SystemRoot\Temp" }

$cachePaths = @(
    "$UserRoot\AppData\Local\npm-cache",
    "$UserRoot\AppData\Local\go-build",
    "$UserRoot\AppData\Local\pip\Cache",
    "$UserRoot\AppData\Local\uv\cache",
    "$UserRoot\AppData\Local\ms-playwright"
) + $tempPaths + @(
    "$UserRoot\AppData\Roaming\Cursor\CachedExtensionVSIXs",
    "$UserRoot\AppData\Roaming\Cursor\Cache",
    "$UserRoot\AppData\Roaming\Cursor\CachedData",
    "$UserRoot\AppData\Roaming\Cursor\logs",
    "$UserRoot\AppData\Local\Google\Chrome\User Data\Default\Cache",
    "$UserRoot\AppData\Local\Google\Chrome\User Data\Default\Code Cache",
    "$UserRoot\AppData\Local\Google\Chrome\User Data\Default\GPUCache",
    "$UserRoot\AppData\Local\Google\Chrome\User Data\Default\Service Worker\CacheStorage",
    "$UserRoot\AppData\Local\Microsoft\Edge\User Data\Default\Cache",
    "$UserRoot\AppData\Local\Microsoft\Edge\User Data\Default\Code Cache",
    "$UserRoot\AppData\Local\Microsoft\Edge\User Data\Default\GPUCache"
)

foreach ($p in $cachePaths) { Clear-Cache $p }

if ($SkipDism) {
    Log 'Skipping DISM component cleanup (-SkipDism).'
} else {
    Log 'Running DISM component cleanup (WinSxS)...'
    $dism = Start-Process -FilePath "$env:SystemRoot\System32\dism.exe" `
        -ArgumentList '/Online', '/Cleanup-Image', '/StartComponentCleanup' `
        -Wait -PassThru -NoNewWindow
    Log "DISM exit code: $($dism.ExitCode)"
}

$endFree = Get-FreeGB
Log "===== Cleanup finished ($driveLabel free after: $endFree GB, reclaimed: $([math]::Round($endFree - $startFree, 2)) GB) ====="
