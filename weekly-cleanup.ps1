$ErrorActionPreference = 'SilentlyContinue'

$UserRoot = 'C:\Users\Lenovo'
$LogDir   = Join-Path $PSScriptRoot 'logs'
New-Item -ItemType Directory -Path $LogDir -Force | Out-Null
$Log = Join-Path $LogDir ("cleanup-{0}.log" -f (Get-Date -Format 'yyyyMMdd'))

function Log($m) {
    $line = "[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m
    Add-Content -LiteralPath $Log -Value $line
}

function Get-FreeGB {
    [math]::Round((Get-PSDrive C).Free / 1GB, 2)
}

function Clear-Cache($path) {
    if (Test-Path -LiteralPath $path) {
        $before = (Get-ChildItem -LiteralPath $path -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
        Get-ChildItem -LiteralPath $path -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
        $after = (Get-ChildItem -LiteralPath $path -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
        Log ("{0,7:N0} MB freed  {1}" -f (($before - $after) / 1MB), $path)
    }
}

$startFree = Get-FreeGB
Log "===== Weekly cleanup started (C: free before: $startFree GB) ====="

$cachePaths = @(
    "$UserRoot\AppData\Local\npm-cache",
    "$UserRoot\AppData\Local\go-build",
    "$UserRoot\AppData\Local\pip\Cache",
    "$UserRoot\AppData\Local\uv\cache",
    "$UserRoot\AppData\Local\ms-playwright",
    "$UserRoot\AppData\Local\Temp",
    "$env:SystemRoot\Temp",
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

Log 'Running DISM component cleanup (WinSxS)...'
$dism = Start-Process -FilePath "$env:SystemRoot\System32\dism.exe" `
    -ArgumentList '/Online', '/Cleanup-Image', '/StartComponentCleanup' `
    -Wait -PassThru -NoNewWindow
Log "DISM exit code: $($dism.ExitCode)"

$endFree = Get-FreeGB
Log "===== Cleanup finished (C: free after: $endFree GB, reclaimed: $([math]::Round($endFree - $startFree, 2)) GB) ====="
