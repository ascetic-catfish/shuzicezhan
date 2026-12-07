[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
$Root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$RunDir = Join-Path $Root "data\run"

function Stop-ProjectProcess([int]$ProcessId, [string]$Label) {
    $process = Get-CimInstance Win32_Process -Filter "ProcessId=$ProcessId" -ErrorAction SilentlyContinue
    $commandLine = if ($process) { [string]$process.CommandLine } else { "" }
    $nativeProcess = Get-Process -Id $ProcessId -ErrorAction SilentlyContinue
    $processPath = if ($nativeProcess) { [string]$nativeProcess.Path } else { "" }
    if (-not $process -and -not $nativeProcess) { return $false }
    if ($commandLine -notlike "*$Root*" -and $processPath -notlike "*$Root*") {
        Write-Warning "$Label (PID $ProcessId) does not belong to this project; skipped."
        return $false
    }
    Stop-Process -Id $ProcessId -Force -ErrorAction SilentlyContinue
    Write-Host "Stopped $Label (PID $ProcessId)." -ForegroundColor DarkGray
    return $true
}

$stopped = $false
foreach ($name in @("backend", "frontend")) {
    $pidFile = Join-Path $RunDir "$name.pid"
    if (-not (Test-Path -LiteralPath $pidFile)) { continue }
    $raw = (Get-Content -LiteralPath $pidFile -Raw).Trim()
    $processId = 0
    if ([int]::TryParse($raw, [ref]$processId)) {
        if (Stop-ProjectProcess $processId $name) { $stopped = $true }
    }
    Remove-Item -LiteralPath $pidFile -Force -ErrorAction SilentlyContinue
}

foreach ($port in @(3000, 8000)) {
    $connections = Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue
    foreach ($connection in $connections) {
        $process = Get-CimInstance Win32_Process -Filter "ProcessId=$($connection.OwningProcess)" -ErrorAction SilentlyContinue
        $commandLine = if ($process) { [string]$process.CommandLine } else { "" }
        $nativeProcess = Get-Process -Id $connection.OwningProcess -ErrorAction SilentlyContinue
        $processPath = if ($nativeProcess) { [string]$nativeProcess.Path } else { "" }
        if ($commandLine -like "*$Root*" -or $processPath -like "*$Root*") {
            Stop-Process -Id $connection.OwningProcess -Force -ErrorAction SilentlyContinue
            Write-Host "Stopped project process on port $port (PID $($connection.OwningProcess))." -ForegroundColor DarkGray
            $stopped = $true
        }
    }
}

Start-Sleep -Milliseconds 500
if ($stopped) {
    Write-Host "Digital Curation Platform stopped." -ForegroundColor Green
} else {
    Write-Host "No running project services were found." -ForegroundColor DarkGray
}

