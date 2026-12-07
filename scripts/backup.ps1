[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
$Root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$Python = Join-Path $Root ".venv\Scripts\python.exe"
$BackupScript = Join-Path $PSScriptRoot "backup.py"

if (-not (Test-Path -LiteralPath $Python)) {
    throw "Project virtual environment not found. Run start.bat first."
}

$target = & $Python $BackupScript
if ($LASTEXITCODE -ne 0) { throw "Backup failed." }
Write-Host "Backup complete:" -ForegroundColor Green
Write-Host $target

