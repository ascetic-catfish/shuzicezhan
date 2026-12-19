[CmdletBinding()]
param(
    [switch]$Rebuild,
    [switch]$NoBrowser
)

$ErrorActionPreference = "Stop"
$Root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$BackendDir = Join-Path $Root "backend"
$FrontendDir = Join-Path $Root "frontend"
$DataDir = Join-Path $Root "data"
$RunDir = Join-Path $DataDir "run"
$Python = Join-Path $Root ".venv\Scripts\python.exe"
$EnvFile = Join-Path $Root ".env"
$EnvExample = Join-Path $Root ".env.example"

New-Item -ItemType Directory -Force -Path $DataDir, $RunDir | Out-Null

function Find-NodeTool([string]$Name) {
    $command = Get-Command $Name -ErrorAction SilentlyContinue
    if ($command) { return $command.Source }
    $fallback = Join-Path "D:\nodejs" $Name
    if (Test-Path -LiteralPath $fallback) { return $fallback }
    throw "Cannot find $Name. Install Node.js 20 or newer first."
}

function Test-Url([string]$Url) {
    try {
        $response = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec 2
        return $response.StatusCode -ge 200 -and $response.StatusCode -lt 400
    } catch {
        return $false
    }
}

function Wait-Url([string]$Url, [int]$Seconds = 60) {
    $deadline = (Get-Date).AddSeconds($Seconds)
    while ((Get-Date) -lt $deadline) {
        if (Test-Url $Url) { return $true }
        Start-Sleep -Milliseconds 500
    }
    return $false
}

function Show-LogTail([string]$Path) {
    if (Test-Path -LiteralPath $Path) {
        Write-Host "--- $Path ---" -ForegroundColor DarkYellow
        Get-Content -LiteralPath $Path -Tail 30
    }
}

function Invoke-NativeQuiet([string]$FilePath, [string[]]$ArgumentList) {
    # python/pip/npm 会把进度和警告写到 stderr。脚本开着 $ErrorActionPreference = "Stop",
    # 而 Windows PowerShell 5.1 会把原生命令的第一行 stderr 变成终止性 NativeCommandError,
    # 导致"检测依赖失败 -> 安装依赖"的兜底分支永远走不到。这里把 stderr 并入 stdout 并
    # 临时放宽偏好, 让成功与否只由真实退出码决定。
    $previous = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        & $FilePath @ArgumentList 2>&1 | ForEach-Object { Write-Host "$_" }
    } finally {
        $ErrorActionPreference = $previous
    }
    return [int]$LASTEXITCODE
}

function Get-EnvValue([string]$Name) {
    if (-not (Test-Path -LiteralPath $EnvFile)) { return "" }
    $match = Get-Content -LiteralPath $EnvFile |
        Where-Object { $_ -match "^\s*$([regex]::Escape($Name))\s*=" } |
        Select-Object -Last 1
    if (-not $match) { return "" }
    return (($match -split "=", 2)[1]).Trim()
}

$Node = Find-NodeTool "node.exe"
$Npm = Find-NodeTool "npm.cmd"

# The tour page hands the visitor to a Godot Web build served by
# scripts/serve_web.py (COOP/COEP + /bundles + /api proxy). Without it the
# "enter the hall" button lands on ERR_CONNECTION_REFUSED, so it is part of the
# start set, not an optional extra.
$WebPort = 8130
$WebUrl = "http://127.0.0.1:$WebPort/museum/index.html"
$WebOut = Join-Path $DataDir "webserve.out.log"
$WebErr = Join-Path $DataDir "webserve.err.log"
$ServeScript = Join-Path $Root "scripts\serve_web.py"

function Start-WebServe {
    if (Test-Url $WebUrl) { return $null }
    $WebPython = if (Test-Path -LiteralPath $Python) { $Python } else { "python" }
    $process = Start-Process -FilePath $WebPython -ArgumentList @($ServeScript, "--port", "$WebPort") -WorkingDirectory $Root -WindowStyle Hidden -PassThru -RedirectStandardOutput $WebOut -RedirectStandardError $WebErr
    Set-Content -LiteralPath (Join-Path $RunDir "webserve.pid") -Value $process.Id -Encoding ascii
    return $process
}

function Wait-WebServe([int]$Seconds = 30) {
    $deadline = (Get-Date).AddSeconds($Seconds)
    while ((Get-Date) -lt $deadline) {
        if (Test-Url $WebUrl) { return $true }
        Start-Sleep -Milliseconds 500
    }
    return $false
}

$backendUp = Test-Url "http://127.0.0.1:8000/api/health"
$frontendUp = Test-Url "http://127.0.0.1:3000"
$webUp = Test-Url $WebUrl
if ($backendUp -and $frontendUp) {
    if (-not $webUp) {
        Write-Host "Starting the exhibition web server on port $WebPort..." -ForegroundColor Cyan
        $started = Start-WebServe
        if (-not (Wait-WebServe 30)) {
            if ($started -and (Get-Process -Id $started.Id -ErrorAction SilentlyContinue)) { Stop-Process -Id $started.Id -Force }
            Show-LogTail $WebErr
            throw "The exhibition web server did not become ready within 30 seconds."
        }
    }
    Write-Host "Services are already running." -ForegroundColor Green
    Write-Host "Frontend: http://127.0.0.1:3000"
    Write-Host "API:  http://127.0.0.1:8000/docs"
    Write-Host "Web hall: http://127.0.0.1:$WebPort/museum/index.html?venue=museum"
    if (-not $NoBrowser) { Start-Process "http://127.0.0.1:3000" }
    exit 0
}
if ($backendUp -or $frontendUp) {
    throw "Port 3000 or 8000 is partially occupied. Run stop.bat or inspect the other process."
}

if (-not (Test-Path -LiteralPath $Python)) {
    Write-Host "Creating Python virtual environment..." -ForegroundColor Cyan
    $launcher = Get-Command py -ErrorAction SilentlyContinue
    if ($launcher) {
        $venvExit = Invoke-NativeQuiet $launcher.Source @("-3", "-m", "venv", (Join-Path $Root ".venv"))
    } else {
        $python = Get-Command python -ErrorAction SilentlyContinue
        if (-not $python) { throw "Python not found. Install Python 3.11-3.14 first." }
        $venvExit = Invoke-NativeQuiet $python.Source @("-m", "venv", (Join-Path $Root ".venv"))
    }
    if ($venvExit -ne 0) { throw "Failed to create .venv." }
}

$depsExit = Invoke-NativeQuiet $Python @("-c", "import fastapi, uvicorn, sqlalchemy, PIL, trimesh, trafilatura")
if ($depsExit -ne 0) {
    Write-Host "Installing backend dependencies..." -ForegroundColor Cyan
    $pipExit = Invoke-NativeQuiet $Python @("-m", "pip", "install", "--disable-pip-version-check", "-r", (Join-Path $BackendDir "requirements.txt"))
    if ($pipExit -ne 0) { throw "Backend dependency installation failed." }
}

if (-not (Test-Path -LiteralPath (Join-Path $FrontendDir "node_modules"))) {
    Write-Host "Installing frontend dependencies..." -ForegroundColor Cyan
    Push-Location $FrontendDir
    try {
        $npmExit = Invoke-NativeQuiet $Npm @("install", "--no-audit", "--no-fund")
        if ($npmExit -ne 0) { throw "Frontend dependency installation failed." }
    } finally {
        Pop-Location
    }
}

if ($Rebuild -or -not (Test-Path -LiteralPath (Join-Path $FrontendDir ".next\BUILD_ID"))) {
    $needsBuild = $true
} else {
    $buildIdFile = Get-Item -LiteralPath (Join-Path $FrontendDir ".next\BUILD_ID")
    $sourceRoots = @(
        (Join-Path $FrontendDir "app"),
        (Join-Path $FrontendDir "components"),
        (Join-Path $FrontendDir "lib"),
        (Join-Path $FrontendDir "public")
    )
    $newer = Get-ChildItem -Path $sourceRoots -Recurse -File -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTimeUtc -gt $buildIdFile.LastWriteTimeUtc } |
        Select-Object -First 1
    foreach ($configFile in @("next.config.mjs", "tailwind.config.ts", "postcss.config.mjs", "package.json")) {
        $candidate = Join-Path $FrontendDir $configFile
        if ((Test-Path -LiteralPath $candidate) -and (Get-Item -LiteralPath $candidate).LastWriteTimeUtc -gt $buildIdFile.LastWriteTimeUtc) {
            $newer = $candidate
            break
        }
    }
    $needsBuild = [bool]$newer
}

if ($needsBuild) {
    Write-Host "Building the frontend production bundle..." -ForegroundColor Cyan
    Push-Location $FrontendDir
    try {
        $buildExit = Invoke-NativeQuiet $Npm @("run", "build")
        if ($buildExit -ne 0) { throw "Frontend build failed." }
    } finally {
        Pop-Location
    }
}

if (-not (Test-Path -LiteralPath $EnvFile) -and (Test-Path -LiteralPath $EnvExample)) {
    Copy-Item -LiteralPath $EnvExample -Destination $EnvFile
    Write-Host "Created .env from .env.example (mock mode by default)." -ForegroundColor DarkGray
}

$Database = Join-Path $DataDir "curation.db"
if (-not (Test-Path -LiteralPath $Database)) {
    Write-Host "First run: generating the sample exhibition..." -ForegroundColor Cyan
    Push-Location $BackendDir
    try {
        $seedExit = Invoke-NativeQuiet $Python @("-m", "app.seed")
        if ($seedExit -ne 0) { throw "Sample exhibition generation failed." }
    } finally {
        Pop-Location
    }
}

$BackendOut = Join-Path $DataDir "backend.out.log"
$BackendErr = Join-Path $DataDir "backend.err.log"
$FrontendOut = Join-Path $DataDir "frontend.out.log"
$FrontendErr = Join-Path $DataDir "frontend.err.log"

Write-Host "Starting backend..." -ForegroundColor Cyan
$backend = Start-Process -FilePath $Python -ArgumentList @("-m", "uvicorn", "app.main:app", "--host", "127.0.0.1", "--port", "8000") -WorkingDirectory $BackendDir -WindowStyle Hidden -PassThru -RedirectStandardOutput $BackendOut -RedirectStandardError $BackendErr
Set-Content -LiteralPath (Join-Path $RunDir "backend.pid") -Value $backend.Id -Encoding ascii

if (-not (Wait-Url "http://127.0.0.1:8000/api/health" 45)) {
    if (Get-Process -Id $backend.Id -ErrorAction SilentlyContinue) { Stop-Process -Id $backend.Id -Force }
    Show-LogTail $BackendErr
    throw "Backend did not become ready within 45 seconds."
}

Write-Host "Starting frontend..." -ForegroundColor Cyan
$NextBin = Join-Path $FrontendDir "node_modules\next\dist\bin\next"
$frontend = Start-Process -FilePath $Node -ArgumentList @($NextBin, "start", "-p", "3000") -WorkingDirectory $FrontendDir -WindowStyle Hidden -PassThru -RedirectStandardOutput $FrontendOut -RedirectStandardError $FrontendErr
Set-Content -LiteralPath (Join-Path $RunDir "frontend.pid") -Value $frontend.Id -Encoding ascii

if (-not (Wait-Url "http://127.0.0.1:3000" 45)) {
    if (Get-Process -Id $frontend.Id -ErrorAction SilentlyContinue) { Stop-Process -Id $frontend.Id -Force }
    if (Get-Process -Id $backend.Id -ErrorAction SilentlyContinue) { Stop-Process -Id $backend.Id -Force }
    Remove-Item -LiteralPath (Join-Path $RunDir "backend.pid"), (Join-Path $RunDir "frontend.pid") -Force -ErrorAction SilentlyContinue
    Show-LogTail $FrontendErr
    throw "Frontend did not become ready within 45 seconds."
}

Write-Host "Starting the exhibition web server..." -ForegroundColor Cyan
$webServe = Start-WebServe
if (-not (Wait-WebServe 30)) {
    if ($webServe -and (Get-Process -Id $webServe.Id -ErrorAction SilentlyContinue)) { Stop-Process -Id $webServe.Id -Force }
    Show-LogTail $WebErr
    Write-Host "The halls are not playable without it; run scripts\build_web_packs.py --full to build them." -ForegroundColor Yellow
}

Write-Host ""
Write-Host "Digital Curation Platform is running." -ForegroundColor Green
Write-Host "  Frontend: http://127.0.0.1:3000"
Write-Host "  API:  http://127.0.0.1:8000/docs"
Write-Host "  Web hall: http://127.0.0.1:$WebPort/museum/index.html?venue=museum"
$tripoKey = Get-EnvValue "TRIPO_API_KEY"
if ($tripoKey) {
    Write-Host "  Tripo API: configured (image-to-3D enabled)" -ForegroundColor Green
} else {
    Write-Host "  Tripo API: not configured (image-to-3D button disabled; fill TRIPO_API_KEY in .env)" -ForegroundColor DarkGray
}
Write-Host "  Stop: run stop.bat"
Write-Host ""
if (-not $NoBrowser) { Start-Process "http://127.0.0.1:3000" }

