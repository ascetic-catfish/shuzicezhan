[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
$Root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$RunDir = Join-Path $Root "data\run"

# Ownership test. The start script runs
#   cd <root>\frontend; node node_modules\next\dist\bin\next start -p 3000
# so neither the node executable path (D:\nodejs\node.exe) nor its command line
# (a relative node_modules path) contains the project root. Checking only those
# two places declared the frontend "not ours" and left it running, so the parent
# process command line (which does carry the cd) is consulted as well.
function Test-ProjectOwned {
    param(
        $Process,
        [string]$CommandLine,
        [string]$ProcessPath
    )
    if ($CommandLine -like "*$Root*") { return $true }
    if ($ProcessPath -like "*$Root*") { return $true }
    if (-not $Process) { return $false }
    $parentId = $Process.ParentProcessId
    if (-not $parentId) { return $false }
    $parent = Get-CimInstance Win32_Process -Filter "ProcessId=$parentId" -ErrorAction SilentlyContinue
    if (-not $parent) { return $false }
    $parentCommandLine = [string]$parent.CommandLine
    return ($parentCommandLine -like "*$Root*")
}

function Stop-ProjectProcess {
    param(
        [int]$ProcessId,
        [string]$Label
    )
    $process = Get-CimInstance Win32_Process -Filter "ProcessId=$ProcessId" -ErrorAction SilentlyContinue
    $commandLine = if ($process) { [string]$process.CommandLine } else { "" }
    $nativeProcess = Get-Process -Id $ProcessId -ErrorAction SilentlyContinue
    $processPath = if ($nativeProcess) { [string]$nativeProcess.Path } else { "" }
    if (-not $process -and -not $nativeProcess) { return $false }
    if (-not (Test-ProjectOwned -Process $process -CommandLine $commandLine -ProcessPath $processPath)) {
        Write-Warning "$Label (PID $ProcessId) does not belong to this project; skipped."
        return $false
    }
    Stop-Process -Id $ProcessId -Force -ErrorAction SilentlyContinue
    Write-Host "Stopped $Label (PID $ProcessId)." -ForegroundColor DarkGray
    return $true
}

$stopped = $false
foreach ($name in @("backend", "frontend", "webserve")) {
    $pidFile = Join-Path $RunDir "$name.pid"
    if (-not (Test-Path -LiteralPath $pidFile)) { continue }
    $raw = (Get-Content -LiteralPath $pidFile -Raw).Trim()
    $processId = 0
    if ([int]::TryParse($raw, [ref]$processId)) {
        if (Stop-ProjectProcess -ProcessId $processId -Label $name) { $stopped = $true }
    }
    Remove-Item -LiteralPath $pidFile -Force -ErrorAction SilentlyContinue
}

foreach ($port in @(3000, 8000, 8130)) {
    $connections = Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue
    foreach ($connection in $connections) {
        $ownerId = $connection.OwningProcess
        $process = Get-CimInstance Win32_Process -Filter "ProcessId=$ownerId" -ErrorAction SilentlyContinue
        $commandLine = if ($process) { [string]$process.CommandLine } else { "" }
        $nativeProcess = Get-Process -Id $ownerId -ErrorAction SilentlyContinue
        $processPath = if ($nativeProcess) { [string]$nativeProcess.Path } else { "" }
        if (Test-ProjectOwned -Process $process -CommandLine $commandLine -ProcessPath $processPath) {
            Stop-Process -Id $ownerId -Force -ErrorAction SilentlyContinue
            Write-Host "Stopped project process on port $port (PID $ownerId)." -ForegroundColor DarkGray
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