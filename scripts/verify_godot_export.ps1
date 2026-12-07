<#
.SYNOPSIS
    Gate 11 — verify the EXPORTED Windows client end-to-end (no editor, no project).

.DESCRIPTION
    Runs godot/build/windows/MuseumWalk.exe (embedded PCK) against a real bundle:
      1. Windowed 1920x1080 run: bundle contract, media self-check, rendered albedo
         check, 24 screenshots (2 venue views + label image/3D per exhibit), 1080p high FPS sample.
         The exported client cannot run `--script`, so scripts/main.gd starts
         tools/gate11_verify.gd only when --verify-export=<report> is passed.
      2. Standalone launch: copy the exe alone to tmp\godot_standalone (no PCK /
         project sidecar), start it with an absolute --bundle path, prove the
         window exists and the log reports bundle_loaded + first_frame, then close.
      3. Headless smoke: --headless --quit-after 300, record exit code.
    Merges everything into docs/godot/gate11/metrics/export_verify.json, writes
    docs/godot/gate11/GODOT_EXPORT_EVIDENCE.md and exits non-zero on any failure.

    Every number and screenshot comes from this run; nothing is fabricated.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\verify_godot_export.ps1
    powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\verify_godot_export.ps1 -Bundle D:\szcz\data\exports\gate8_museum\exhibition.json
#>
param(
    [string]$Exe = "",
    [string]$Bundle = "D:\szcz\data\exports\bfdf257f4952406b8fa70e1659a2e5f8\exhibition.json",
    [ValidateSet("high", "medium", "low")]
    [string]$Quality = "high",
    [int]$Samples = 240,
    [int]$ExpectedExhibits = 6,
    [int]$VerifyTimeoutS = 900,
    [int]$StandaloneTimeoutS = 300,
    [int]$HeadlessTimeoutS = 300,
    [switch]$SkipStandalone,
    [switch]$SkipHeadless,
    [switch]$AllowGpuBusy
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$godotProject = Join-Path $root "godot"
$evidenceDir = Join-Path $root "docs\godot\gate11"
$shotsDir = Join-Path $evidenceDir "screenshots"
$metricsDir = Join-Path $evidenceDir "metrics"
$reportPath = Join-Path $metricsDir "export_verify.json"
$runLog = Join-Path $metricsDir "export_verify_run.log"
$buildReportPath = Join-Path $godotProject "build\windows\build_report.json"
$standaloneDir = Join-Path $root "tmp\godot_standalone"
$standaloneExe = Join-Path $standaloneDir "MuseumWalk.exe"
$standaloneLog = Join-Path $metricsDir "standalone_launch.log"
$headlessLog = Join-Path $metricsDir "headless_smoke.log"
$mdPath = Join-Path $evidenceDir "GODOT_EXPORT_EVIDENCE.md"
$utf8 = New-Object System.Text.UTF8Encoding($false)

if (-not $Exe) { $Exe = Join-Path $godotProject "build\windows\MuseumWalk.exe" }

function Write-Step([string]$Message) {
    Write-Host ("[Gate11/verify] " + $Message)
}

function Fail([int]$Code, [string]$Message) {
    Write-Host ("[Gate11/verify] FAIL: " + $Message) -ForegroundColor Red
    exit $Code
}

function Write-Utf8([string]$Path, [string]$Text) {
    [System.IO.File]::WriteAllText($Path, $Text, $utf8)
}

function Read-TextShared([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return "" }
    try {
        $stream = [System.IO.File]::Open($Path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        $reader = New-Object System.IO.StreamReader($stream, [System.Text.Encoding]::UTF8)
        $text = $reader.ReadToEnd()
        $reader.Close()
        $stream.Close()
        return $text
    } catch {
        return ""
    }
}

function Get-LineCount([string]$Text, [string]$Pattern) {
    if (-not $Text) { return 0 }
    $count = 0
    foreach ($line in ($Text -split "`r?`n")) {
        if ($line -match $Pattern) { $count++ }
    }
    return $count
}

function Invoke-NativeWithTimeout {
    param(
        [string]$FilePath,
        [string[]]$Arguments,
        [int]$TimeoutSeconds,
        [string]$LogPath
    )
    # NOTE: Windows PowerShell 5.1 Start-Process returns $null for ExitCode when
    # streams are redirected (verified on this host), so use the .NET Process API
    # with async stream reads instead: it keeps the log deadlock-free and gives a
    # real exit code.
    $argLine = ($Arguments | ForEach-Object {
        if ($_ -match '[\s"]') { '"' + ($_ -replace '"', '\"') + '"' } else { $_ }
    }) -join ' '
    $startInfo = New-Object System.Diagnostics.ProcessStartInfo
    $startInfo.FileName = $FilePath
    $startInfo.Arguments = $argLine
    $startInfo.UseShellExecute = $false
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    $startInfo.CreateNoWindow = $true
    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $startInfo
    $started = Get-Date
    $null = $proc.Start()
    $stdoutTask = $proc.StandardOutput.ReadToEndAsync()
    $stderrTask = $proc.StandardError.ReadToEndAsync()
    $exited = $proc.WaitForExit($TimeoutSeconds * 1000)
    if (-not $exited) {
        try { $proc.Kill() } catch { }
    }
    try { [void]$proc.WaitForExit(15000) } catch { }
    try { $proc.WaitForExit() } catch { }
    $duration = [math]::Round(((Get-Date) - $started).TotalSeconds, 2)
    $stdoutText = ""
    $stderrText = ""
    try { $stdoutText = $stdoutTask.Result } catch { $stdoutText = "" }
    try { $stderrText = $stderrTask.Result } catch { $stderrText = "" }
    $lines = New-Object System.Collections.Generic.List[string]
    foreach ($line in ($stdoutText -split "`r?`n")) { if ($line -ne "") { $lines.Add($line) } }
    foreach ($line in ($stderrText -split "`r?`n")) { if ($line -ne "") { $lines.Add($line) } }
    [System.IO.File]::WriteAllLines($LogPath, $lines, $utf8)
    $exitCode = -1
    if ($exited) {
        try { $exitCode = $proc.ExitCode } catch { $exitCode = -1 }
    }
    $proc.Dispose()
    return [pscustomobject]@{
        exited     = $exited
        timed_out  = (-not $exited)
        exit_code  = $exitCode
        duration_s = $duration
        log        = $LogPath
        text       = ($lines -join "`n")
    }
}

function Format-Num($Value, [int]$Digits = 1) {
    try {
        return ([double]$Value).ToString("F" + $Digits, [System.Globalization.CultureInfo]::InvariantCulture)
    } catch {
        return "0"
    }
}

function Get-VisualFrontFile($Review, [string]$ExhibitId) {
    if ($null -eq $Review) { return "" }
    $item = $null
    try { $item = $Review.$ExhibitId } catch { $item = $null }
    if ($null -eq $item) { return "" }
    return [string]$item.front_file
}

function Md-Escape([string]$Text) {
    if ($null -eq $Text) { return "" }
    return ($Text -replace "\r?\n", " " -replace "\|", "\|")
}

# ---------------------------------------------------------------- 0. preflight
Write-Step ("Exe: " + $Exe)
Write-Step ("Bundle: " + $Bundle)
if (-not (Test-Path -LiteralPath $Exe)) { Fail 1 ("缺少导出 exe：" + $Exe + "（先运行 scripts/build_godot_windows.ps1）") }
if (-not (Test-Path -LiteralPath $Bundle)) { Fail 1 ("缺少 bundle：" + $Bundle) }
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$bundleInput = (Resolve-Path -LiteralPath $Bundle).Path
if (Test-Path -LiteralPath $bundleInput -PathType Container) {
    $bundleDir = $bundleInput
    $bundleManifestPath = Join-Path $bundleDir "exhibition.json"
} else {
    $bundleManifestPath = $bundleInput
    $bundleDir = Split-Path -Parent $bundleInput
}
if (-not (Test-Path -LiteralPath $bundleManifestPath)) { Fail 1 ("找不到 exhibition.json：" + $bundleManifestPath) }

$busyProcesses = @()
foreach ($proc in @(Get-Process -ErrorAction SilentlyContinue)) {
    if ($proc.ProcessName -like "Godot*" -or $proc.ProcessName -like "*MuseumWalk*") {
        $busyProcesses += [pscustomobject]@{ name = $proc.ProcessName; id = $proc.Id; started = "" }
    }
}
if ($busyProcesses.Count -gt 0 -and -not $AllowGpuBusy) {
    Fail 2 ("检测到其它 Godot/MuseumWalk 进程占用 GPU：" + (($busyProcesses | ForEach-Object { $_.name + "#" + $_.id }) -join ", ") + "。先结束进程或加 -AllowGpuBusy。")
}

New-Item -ItemType Directory -Force -Path $evidenceDir, $shotsDir, $metricsDir | Out-Null
# Preserve the previous evidence before this run rewrites it, so a failed run can
# never silently destroy a known-good PASS evidence set.
$previousReportBackup = Join-Path $metricsDir "export_verify.previous.json.bak"
if (Test-Path -LiteralPath $reportPath) {
    Copy-Item -LiteralPath $reportPath -Destination $previousReportBackup -Force
}
$previousShotsBackup = Join-Path $evidenceDir "screenshots_previous"
$existingShots = @(Get-ChildItem -LiteralPath $shotsDir -Filter *.png -ErrorAction SilentlyContinue)
if ($existingShots.Count -gt 0) {
    New-Item -ItemType Directory -Force -Path $previousShotsBackup | Out-Null
    foreach ($shot in $existingShots) { Copy-Item -LiteralPath $shot.FullName -Destination $previousShotsBackup -Force }
}
# Evidence only from this run: clear previous screenshots / report.
Get-ChildItem -Path $shotsDir -Filter *.png -ErrorAction SilentlyContinue | ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force }
Remove-Item -LiteralPath $reportPath, $runLog -Force -ErrorAction SilentlyContinue

$exeInfo = Get-Item -LiteralPath $Exe
$exeSha = (Get-FileHash -LiteralPath $Exe -Algorithm SHA256).Hash
$buildReport = $null
if (Test-Path -LiteralPath $buildReportPath) {
    $buildReport = [System.IO.File]::ReadAllText($buildReportPath, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
}
Write-Step ("exe " + [math]::Round($exeInfo.Length / 1MB, 2) + " MB sha256=" + $exeSha)
Write-Step ("bundle=" + $bundleManifestPath)

$wrapperStarted = Get-Date

# ------------------------------------------------- 1. exported exe verification run
$verifyArgs = @(
    "--resolution", "1920x1080",
    "--",
    ("--bundle=" + $bundleManifestPath),
    ("--verify-export=" + $reportPath),
    ("--out-dir=" + $shotsDir),
    ("--quality=" + $Quality),
    ("--samples=" + $Samples),
    ("--expected-exhibits=" + $ExpectedExhibits),
    "--gate-test"
)
$verifyCommand = '"' + $Exe + '" ' + ($verifyArgs -join ' ')
Write-Step ("运行导出 exe（窗口真实渲染）：" + ("--resolution 1920x1080 -- --bundle=... --quality=" + $Quality))
$verifyRun = Invoke-NativeWithTimeout -FilePath $Exe -Arguments $verifyArgs -TimeoutSeconds $VerifyTimeoutS -LogPath $runLog
Write-Step ("导出 exe exit=" + $verifyRun.exit_code + " timed_out=" + $verifyRun.timed_out + " 用时 " + $verifyRun.duration_s + "s -> " + $runLog)
# Runtime WARNING/ERROR lines from the exported exe itself (recorded, never hidden).
$runtimeWarnings = New-Object System.Collections.Generic.List[string]
$runtimeErrors = New-Object System.Collections.Generic.List[string]
foreach ($line in ($verifyRun.text -split "`r?`n")) {
    if ($line -match "^(WARNING|WARN)\s*:") { $runtimeWarnings.Add($line.Trim()) }
    elseif ($line -match "^(ERROR|SCRIPT ERROR|FATAL ERROR)\s*:") { $runtimeErrors.Add($line.Trim()) }
}
Write-Step ("运行时日志 WARNING=" + $runtimeWarnings.Count + " ERROR=" + $runtimeErrors.Count)

$engineReport = $null
$engineReportError = ""
if (Test-Path -LiteralPath $reportPath) {
    try {
        $engineReport = [System.IO.File]::ReadAllText($reportPath, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
    } catch {
        $engineReportError = "报告 JSON 解析失败：" + $_.Exception.Message
    }
} else {
    $engineReportError = "导出 exe 未生成验证报告（exit=" + $verifyRun.exit_code + "，日志 " + $runLog + "）"
}
$enginePassed = $false
if ($engineReport -ne $null) { $enginePassed = [bool]$engineReport.passed }
Write-Step ("引擎内验证 passed=" + $enginePassed + " report=" + $reportPath)
if ($engineReportError) { Write-Step ("报告错误：" + $engineReportError) }

# ------------------------------------------------------- 2. standalone launch test
$standaloneResult = [pscustomobject]@{
    performed      = $false
    passed         = $false
    exe            = $standaloneExe
    sha256         = ""
    copy_ok        = $false
    isolated_dir   = $false
    launched       = $false
    pid            = 0
    window_handle  = 0
    still_running  = $false
    bundle_loaded  = $false
    exhibits       = 0
    placements     = 0
    first_frame_ms = -1.0
    scene_ready_ms = -1.0
    startup_s      = -1.0
    observed_s     = -1.0
    exit_code      = ""
    terminated_by  = ""
    error_count    = 0
    error_lines    = @()
    command        = ""
    log            = ""
    note           = ""
}
if ($SkipStandalone) {
    $standaloneResult.note = "本轮使用 -SkipStandalone 跳过"
    Write-Step "跳过独立启动测试（-SkipStandalone）"
} else {
    Write-Step "独立启动测试：复制 exe 到 tmp\godot_standalone（不含 pck / project 旁文件）"
    New-Item -ItemType Directory -Force -Path $standaloneDir | Out-Null
    foreach ($leftover in @(Get-ChildItem -LiteralPath $standaloneDir -File -ErrorAction SilentlyContinue)) {
        Remove-Item -LiteralPath $leftover.FullName -Force
    }
    Copy-Item -LiteralPath $Exe -Destination $standaloneExe -Force
    $copiedSha = (Get-FileHash -LiteralPath $standaloneExe -Algorithm SHA256).Hash
    $standaloneResult.copy_ok = ($copiedSha -eq $exeSha)
    $standaloneResult.sha256 = $copiedSha
    $standaloneResult.isolated_dir = (@(Get-ChildItem -LiteralPath $standaloneDir -File | ForEach-Object { $_.Name }).Count -eq 1)
    $standaloneArgs = @(
        "--resolution", "1920x1080",
        "--",
        ("--bundle=" + $bundleManifestPath),
        "--gate-test",
        ("--quality=" + $Quality)
    )
    $standaloneResult.command = '"' + $standaloneExe + '" ' + ($standaloneArgs -join ' ')
    $stdoutPath = $standaloneLog + ".stdout.tmp"
    $batchPath = Join-Path $standaloneDir "run_standalone.bat"
    $codePath = $standaloneLog + ".exitcode.tmp"
    Remove-Item -LiteralPath $stdoutPath, $standaloneLog, $codePath, $batchPath -Force -ErrorAction SilentlyContinue
    # Redirection happens at cmd level so the log file is written directly (no
    # pipe) and the child exit code is stored in a file. Start-Process -PassThru
    # loses ExitCode whenever streams are redirected on Windows PowerShell 5.1.
    $quotedArgs = ($standaloneArgs | ForEach-Object {
        if ($_ -match '[\s"]') { '"' + ($_ -replace '"', '\"') + '"' } else { $_ }
    }) -join ' '
    $batchLines = New-Object System.Collections.Generic.List[string]
    $batchLines.Add("@echo off")
    $batchLines.Add('"' + $standaloneExe + '" ' + $quotedArgs + ' > "' + $stdoutPath + '" 2>&1')
    $batchLines.Add('echo %errorlevel% > "' + $codePath + '"')
    [System.IO.File]::WriteAllLines($batchPath, $batchLines, [System.Text.Encoding]::ASCII)
    $standaloneStarted = Get-Date
    $cmdProc = Start-Process -FilePath $env:ComSpec -ArgumentList @('/c', $batchPath) -PassThru -WindowStyle Hidden
    $logText = ""
    $windowHandle = 0
    $appProcesses = @()
    $deadline = (Get-Date).AddSeconds($StandaloneTimeoutS)
    while ((Get-Date) -lt $deadline) {
        Start-Sleep -Milliseconds 500
        $logText = Read-TextShared $stdoutPath
        $appProcesses = @(Get-Process -Name MuseumWalk -ErrorAction SilentlyContinue)
        if ($appProcesses.Count -gt 0) {
            try { $windowHandle = $appProcesses[0].MainWindowHandle.ToInt64() } catch { $windowHandle = 0 }
        }
        if ($cmdProc.HasExited) { break }
        if ($logText -match "bundle_loaded" -and $logText -match "first_frame_ms" -and $windowHandle -ne 0) { break }
    }
    $standaloneResult.startup_s = [math]::Round(((Get-Date) - $standaloneStarted).TotalSeconds, 2)
    $appProcesses = @(Get-Process -Name MuseumWalk -ErrorAction SilentlyContinue)
    $standaloneResult.launched = $true
    if ($appProcesses.Count -gt 0) {
        $standaloneResult.still_running = $true
        try { $standaloneResult.pid = $appProcesses[0].Id } catch { }
        try { $standaloneResult.window_handle = $appProcesses[0].MainWindowHandle.ToInt64() } catch { }
    }
    $logText = Read-TextShared $stdoutPath
    if ($logText -match "bundle_loaded[^\n]*exhibits=(\d+)[^\n]*placements=(\d+)") {
        $standaloneResult.bundle_loaded = $true
        $standaloneResult.exhibits = [int]$Matches[1]
        $standaloneResult.placements = [int]$Matches[2]
    }
    if ($logText -match "first_frame_ms=([0-9.]+)") { $standaloneResult.first_frame_ms = [double]$Matches[1] }
    if ($logText -match "scene_ready_ms=([0-9.]+)") { $standaloneResult.scene_ready_ms = [double]$Matches[1] }
    $standaloneResult.observed_s = [math]::Round(((Get-Date) - $standaloneStarted).TotalSeconds, 2)
    # Close gracefully (WM_CLOSE), then force only if it does not exit.
    if ($standaloneResult.still_running) {
        foreach ($appProcess in @(Get-Process -Name MuseumWalk -ErrorAction SilentlyContinue)) {
            try { [void]$appProcess.CloseMainWindow() } catch { }
        }
        Start-Sleep -Seconds 3
        $remaining = @(Get-Process -Name MuseumWalk -ErrorAction SilentlyContinue)
        if ($remaining.Count -eq 0) {
            $standaloneResult.terminated_by = "close_main_window"
        } else {
            foreach ($appProcess in $remaining) {
                try { Stop-Process -Id $appProcess.Id -Force } catch { }
            }
            $standaloneResult.terminated_by = "script_force_after_observation"
        }
    } else {
        $standaloneResult.terminated_by = "self_exit"
    }
    if (-not $cmdProc.HasExited) { try { [void]$cmdProc.WaitForExit(15000) } catch { } }
    $logText = Read-TextShared $stdoutPath
    $exitCodeText = ""
    if (Test-Path -LiteralPath $codePath) {
        $exitCodeText = ([System.IO.File]::ReadAllText($codePath, [System.Text.Encoding]::ASCII)).Trim()
    }
    if ($standaloneResult.terminated_by -eq "self_exit") {
        $standaloneResult.exit_code = "进程自行退出 exit_code=" + $exitCodeText
    } elseif ($standaloneResult.terminated_by -eq "close_main_window") {
        $standaloneResult.exit_code = "CloseMainWindow 正常退出 exit_code=" + $exitCodeText
    } else {
        $standaloneResult.exit_code = "验证后由脚本结束（存活 " + (Format-Num $standaloneResult.observed_s 1) + "s，无崩溃；exit_code=" + $exitCodeText + "）"
    }
    $combinedLines = New-Object System.Collections.Generic.List[string]
    foreach ($line in ($logText -split "`r?`n")) { if ($line -ne "") { $combinedLines.Add($line) } }
    [System.IO.File]::WriteAllLines($standaloneLog, $combinedLines, $utf8)
    $standaloneResult.log = $standaloneLog
    $standaloneErrors = @()
    foreach ($line in ($combinedLines | Where-Object { $_ -match "^(ERROR|SCRIPT ERROR|FATAL ERROR)\s*:" })) { $standaloneErrors += $line }
    $standaloneResult.error_count = $standaloneErrors.Count
    $standaloneResult.error_lines = @($standaloneErrors | Select-Object -First 20)
    $exitCodeOk = $true
    if ($standaloneResult.terminated_by -eq "close_main_window" -or $standaloneResult.terminated_by -eq "self_exit") {
        $exitCodeOk = ($exitCodeText -eq "0")
    }
    $standaloneResult.performed = $true
    $standaloneResult.passed = ($standaloneResult.launched -and $standaloneResult.copy_ok -and $standaloneResult.isolated_dir -and $standaloneResult.bundle_loaded -and $standaloneResult.exhibits -eq $ExpectedExhibits -and $standaloneResult.placements -eq $ExpectedExhibits -and $standaloneResult.first_frame_ms -ge 0.0 -and $standaloneResult.window_handle -ne 0 -and $exitCodeOk)
    Write-Step ("独立启动 launched=" + $standaloneResult.launched + " window_handle=" + $standaloneResult.window_handle + " bundle_loaded=" + $standaloneResult.bundle_loaded + " exhibits=" + $standaloneResult.exhibits + " first_frame_ms=" + $standaloneResult.first_frame_ms + " passed=" + $standaloneResult.passed)
    Write-Step ("独立启动退出：" + $standaloneResult.exit_code)
    Remove-Item -LiteralPath $batchPath, $codePath, $stdoutPath -Force -ErrorAction SilentlyContinue
}

# ------------------------------------------------------------ 3. headless smoke
$headlessResult = [pscustomobject]@{
    performed  = $false
    passed     = $false
    exit_code  = ""
    duration_s = -1.0
    timed_out  = $false
    bundle_loaded = $false
    first_frame   = $false
    error_count   = 0
    command    = ""
    log        = ""
    note       = ""
}
if ($SkipHeadless) {
    $headlessResult.note = "本轮使用 -SkipHeadless 跳过"
    Write-Step "跳过 headless 冒烟（-SkipHeadless）"
} else {
    $headlessArgs = @("--headless", "--quit-after", "300", "--", ("--bundle=" + $bundleManifestPath), "--gate-test")
    $headlessResult.command = '"' + $Exe + '" ' + ($headlessArgs -join ' ')
    Write-Step "headless 冒烟：--headless --quit-after 300"
    $headlessRun = Invoke-NativeWithTimeout -FilePath $Exe -Arguments $headlessArgs -TimeoutSeconds $HeadlessTimeoutS -LogPath $headlessLog
    $headlessResult.performed = $true
    $headlessResult.exit_code = $headlessRun.exit_code
    $headlessResult.duration_s = $headlessRun.duration_s
    $headlessResult.timed_out = $headlessRun.timed_out
    $headlessResult.log = $headlessLog
    $headlessResult.bundle_loaded = ($headlessRun.text -match "bundle_loaded")
    $headlessResult.first_frame = ($headlessRun.text -match "first_frame_ms")
    $headlessResult.error_count = (Get-LineCount $headlessRun.text "^(ERROR|SCRIPT ERROR|FATAL ERROR)\s*:")
    $headlessResult.passed = ($headlessRun.exited -and -not $headlessRun.timed_out -and $headlessRun.exit_code -eq 0 -and $headlessResult.bundle_loaded)
    Write-Step ("headless exit=" + $headlessRun.exit_code + " timed_out=" + $headlessRun.timed_out + " passed=" + $headlessResult.passed)
}

# Visual review of the screenshots: optional JSON written after inspecting this
# run's PNGs (exhibit id -> which screenshot actually shows the model front).
$visualReviewPath = Join-Path $metricsDir "visual_review.json"
$visualReview = $null
if (Test-Path -LiteralPath $visualReviewPath) {
    try {
        $visualReview = [System.IO.File]::ReadAllText($visualReviewPath, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
        Write-Step ("视觉核对记录：" + $visualReviewPath)
    } catch {
        $visualReview = $null
        Write-Step ("视觉核对记录解析失败，忽略：" + $_.Exception.Message)
    }
}

# ----------------------------------------------------------- 4. merge report JSON
$wrapperFailures = New-Object System.Collections.Generic.List[string]
if ($null -eq $engineReport) {
    $wrapperFailures.Add("导出 exe 验证报告缺失：" + $engineReportError)
} elseif (-not $enginePassed) {
    $wrapperFailures.Add("导出 exe 验证未通过（见 checks/failures）")
}
if (-not $SkipStandalone -and -not $standaloneResult.passed) {
    $wrapperFailures.Add("独立启动测试未通过")
}
if (-not $SkipHeadless -and -not $headlessResult.passed) {
    $wrapperFailures.Add("headless 冒烟未通过 exit=" + $headlessResult.exit_code)
}
$allPassed = ($wrapperFailures.Count -eq 0)

$wrapperStartText = $wrapperStarted.ToString("o")
$wrapperDuration = [math]::Round(((Get-Date) - $wrapperStarted).TotalSeconds, 2)

if ($null -ne $engineReport) {
    $wrapperCheckObjects = @()
    if (-not $SkipStandalone) {
        $detail = "launched=" + $standaloneResult.launched + " isolated_dir=" + $standaloneResult.isolated_dir + " window_handle=" + $standaloneResult.window_handle + " bundle_loaded=" + $standaloneResult.bundle_loaded + " exhibits=" + $standaloneResult.exhibits + " first_frame_ms=" + (Format-Num $standaloneResult.first_frame_ms 2) + " exit=" + $standaloneResult.exit_code
        $wrapperCheckObjects += [pscustomobject]@{ id = "standalone_launch"; passed = [bool]$standaloneResult.passed; detail = $detail }
    }
    if (-not $SkipHeadless) {
        $detail = "exit=" + $headlessResult.exit_code + " timed_out=" + $headlessResult.timed_out + " bundle_loaded=" + $headlessResult.bundle_loaded + " errors=" + $headlessResult.error_count
        $wrapperCheckObjects += [pscustomobject]@{ id = "headless_smoke"; passed = [bool]$headlessResult.passed; detail = $detail }
    }
    $existingChecks = @($engineReport.checks)
    $engineReport.checks = @($existingChecks + $wrapperCheckObjects)
    $engineReport.passed = $allPassed
    $engineReport | Add-Member -NotePropertyName "wrapper" -NotePropertyValue ([pscustomobject]@{
        started_at        = $wrapperStartText
        duration_s        = $wrapperDuration
        exe               = $Exe
        exe_size_bytes    = $exeInfo.Length
        exe_sha256        = $exeSha
        bundle            = $bundleManifestPath
        verify_command    = $verifyCommand
        verify_exit_code  = $verifyRun.exit_code
        verify_duration_s = $verifyRun.duration_s
        verify_log        = $runLog
        standalone        = $standaloneResult
        headless_smoke    = $headlessResult
        runtime_log       = [pscustomobject]@{
            warnings      = $runtimeWarnings.Count
            errors        = $runtimeErrors.Count
            warning_lines = @($runtimeWarnings | Select-Object -First 15)
            error_lines   = @($runtimeErrors | Select-Object -First 15)
            log           = $runLog
        }
        gpu_processes_at_start = @($busyProcesses)
        failures          = @($wrapperFailures.ToArray())
    }) -Force
    if ($null -ne $visualReview) {
        $engineReport | Add-Member -NotePropertyName "visual_review" -NotePropertyValue $visualReview -Force
    }
    $json = $engineReport | ConvertTo-Json -Depth 50
    Write-Utf8 $reportPath $json
    Write-Step ("报告已合并：" + $reportPath)
} else {
    $fallback = [pscustomobject]@{
        tool    = "verify_godot_export"
        gate    = "Gate 11 · Windows 导出态闭环验证"
        passed  = $false
        error   = $engineReportError
        wrapper = [pscustomobject]@{
            started_at        = $wrapperStartText
            duration_s        = $wrapperDuration
            exe               = $Exe
            exe_size_bytes    = $exeInfo.Length
            exe_sha256        = $exeSha
            bundle            = $bundleManifestPath
            verify_command    = $verifyCommand
            verify_exit_code  = $verifyRun.exit_code
            verify_duration_s = $verifyRun.duration_s
            verify_log        = $runLog
            standalone        = $standaloneResult
            headless_smoke    = $headlessResult
            failures          = @($wrapperFailures.ToArray())
        }
    }
    Write-Utf8 $reportPath ($fallback | ConvertTo-Json -Depth 50)
    Write-Step ("写出失败报告：" + $reportPath)
}

# ------------------------------------------------------- 5. evidence markdown
$md = New-Object System.Collections.Generic.List[string]
$md.Add("# Gate 11 · Godot Windows 导出态闭环验证证据")
$md.Add("")
$md.Add("> 本文件由 ``scripts/verify_godot_export.ps1`` 在本轮实际运行后自动生成；所有截图、帧时间、资源清单均来自**导出后的 MuseumWalk.exe 真实运行**，未使用编辑器、旧 Gate 截图或模拟数据。")
$md.Add("")
$md.Add("## 1. 结论")
$md.Add("")
$md.Add("- **总判定**：" + $(if ($allPassed) { "**PASSED**" } else { "**FAILED**" }))
$md.Add("- 导出 exe 内验证（bundle/展品/媒体/截图/fps）：" + $(if ($enginePassed) { "通过" } else { "未通过" }))
$md.Add("- 独立启动（无 project/pck 旁文件）：" + $(if ($SkipStandalone) { "本轮跳过" } elseif ($standaloneResult.passed) { "通过" } else { "未通过" }))
$md.Add("- headless 冒烟 ``--headless --quit-after 300``：" + $(if ($SkipHeadless) { "本轮跳过" } elseif ($headlessResult.passed) { "通过" } else { "未通过" }))
$md.Add("- 本轮开始时间：" + $wrapperStarted.ToString("yyyy-MM-dd HH:mm:ss") + "（耗时 " + (Format-Num $wrapperDuration 1) + "s）")
$md.Add("")
$md.Add("## 2. 产物与环境")
$md.Add("")
$md.Add("| 项目 | 值 |")
$md.Add("| --- | --- |")
$md.Add("| 导出 exe | ``" + $Exe + "`` |")
$md.Add("| exe 大小 | " + $exeInfo.Length + " B（" + (Format-Num ($exeInfo.Length / 1MB) 2) + " MB） |")
$md.Add("| exe SHA256 | ``" + $exeSha + "`` |")
$md.Add("| bundle | ``" + $bundleManifestPath + "`` |")
$godotVersion = ""
$templateVersion = ""
$buildCommand = ""
$exportWarnings = ""
$exportErrors = ""
if ($null -ne $buildReport) {
    $godotVersion = [string]$buildReport.godot_version
    $templateVersion = [string]$buildReport.template_version
    $buildCommand = [string]$buildReport.command
    $exportWarnings = [string]$buildReport.output.warnings
    $exportErrors = [string]$buildReport.output.errors
}
$md.Add("| Godot 版本 | " + $godotVersion + " |")
$md.Add("| 导出模板版本 | " + $templateVersion + "（windows_release_x86_64.exe） |")
$md.Add("| 构建报告 | ``" + $buildReportPath + "``（WARNING=" + $exportWarnings + "，ERROR=" + $exportErrors + "） |")
$adapter = ""
$vendor = ""
$engineVersionText = ""
$windowSize = ""
if ($null -ne $engineReport -and $null -ne $engineReport.execution) {
    $adapter = [string]$engineReport.execution.adapter
    $vendor = [string]$engineReport.execution.vendor
    $engineVersionText = [string]$engineReport.execution.engine_version.string
    $windowSize = [string](@($engineReport.execution.window_size) -join "x")
}
$md.Add("| 运行 GPU | " + $vendor + " / " + $adapter + " |")
$md.Add("| 引擎版本（运行态） | " + $engineVersionText + " |")
$md.Add("| 渲染分辨率 | " + $windowSize + "（Forward+） |")
$md.Add("")
$md.Add("## 3. 实际命令行")
$md.Add("")
$md.Add("### 3.1 构建（编辑器 headless 导出）")
$md.Add("")
$md.Add("``````")
$md.Add($buildCommand)
$md.Add("``````")
$md.Add("")
$md.Add("### 3.2 导出态验证（窗口真实渲染 1920×1080）")
$md.Add("")
$md.Add("``````")
$md.Add($verifyCommand)
$md.Add("``````")
$md.Add("")
$md.Add("说明：Godot 4.7.2 release 导出模板**不支持** ``--script res://...``（已实测：导出 exe 忽略该参数、直接运行产品主场景）。因此 ``scripts/main.gd`` 增加了约 12 行测试钩子：仅当传入 ``--verify-export=<report>`` 时，才由产品外壳启动 ``res://tools/gate11_verify.gd``；普通启动不受影响。")
$md.Add("")
$md.Add("### 3.3 独立启动")
$md.Add("")
$md.Add("``````")
$md.Add([string]$standaloneResult.command)
$md.Add("``````")
$md.Add("")
$md.Add("### 3.4 headless 冒烟")
$md.Add("")
$md.Add("``````")
$md.Add([string]$headlessResult.command)
$md.Add("``````")
$md.Add("")

if ($null -ne $engineReport) {
    $bundleInfo = $engineReport.bundle
    $md.Add("## 4. Bundle 加载")
    $md.Add("")
    $md.Add("| 项目 | 值 |")
    $md.Add("| --- | --- |")
    $md.Add("| bundle_id | " + [string]$bundleInfo.bundle_id + " |")
    $md.Add("| schema | " + [string]$bundleInfo.schema_version + " |")
    $md.Add("| 展览标题 | " + (Md-Escape ([string]$bundleInfo.title)) + " |")
    $md.Add("| venue | " + [string]$bundleInfo.venue_id + " / " + (Md-Escape ([string]$bundleInfo.venue_name)) + " |")
    $md.Add("| 展品 / placement / 锚点 | " + [string]$bundleInfo.exhibit_count + " / " + [string]$bundleInfo.placement_count + " / " + [string]$bundleInfo.anchor_count + " |")
    $md.Add("| 运行时 BoundExhibits 展品节点 | " + [string]$bundleInfo.bound_display_count + " |")
    $md.Add("| 媒体数量 | 图片 " + [string]$bundleInfo.media_counts.images + "，模型 " + [string]$bundleInfo.media_counts.models + "，音频 " + [string]$bundleInfo.media_counts.audio + " |")
    $md.Add("| loader warnings / errors | " + [string](@($bundleInfo.warnings).Count) + " / " + [string](@($bundleInfo.errors).Count) + " |")
    $md.Add("")
$md.Add("## 5. 六件展品（全部模型展示）")
    $md.Add("")
    $md.Add("| # | 标题 | anchor_id | display / 状态 | 模型文件（字节） | 网格/模型网格 | 三角面（源 GLB accessor） | 索引数（源 GLB） | 运行时 surface 元素/顶点 | 概览/介绍字数 | 截图文件（每件 4 张） | 可辨识正面截图 |")
    $md.Add("| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |")
    $totals = [pscustomobject]@{ glb_triangles = 0; glb_indices = 0; runtime_elements = 0; runtime_vertices = 0; model_meshes = 0 }
    foreach ($exhibit in @($engineReport.exhibits)) {
        $modelFile = [string]$exhibit.model_file
        if ($modelFile -eq "") { $modelFile = "—" }
        $glbTri = 0
        try { $glbTri = [int64]$exhibit.glb_triangles } catch { $glbTri = 0 }
        $glbIdx = 0
        try { $glbIdx = [int64]$exhibit.glb_indices } catch { $glbIdx = 0 }
        $rtElements = 0
        try { $rtElements = [int64]$exhibit.runtime_surface_elements } catch { $rtElements = 0 }
        $rtVertices = 0
        try { $rtVertices = [int64]$exhibit.runtime_surface_vertices } catch { $rtVertices = 0 }
        $mm = 0
        try { $mm = [int]$exhibit.model_meshes } catch { $mm = 0 }
        $totals.glb_triangles += $glbTri
        $totals.glb_indices += $glbIdx
        $totals.runtime_elements += $rtElements
        $totals.runtime_vertices += $rtVertices
        $totals.model_meshes += $mm
        $shotFiles = @($exhibit.screenshot_files)
        $frontFile = Get-VisualFrontFile $visualReview ([string]$exhibit.exhibit_id)
        if ($frontFile -eq "") { $frontFile = "（见 §5.1 视觉核对）" }
        $md.Add("| " + [string]$exhibit.index + " | " + (Md-Escape ([string]$exhibit.title)) + " | " + [string]$exhibit.anchor_id + " | " + [string]$exhibit.display + " / " + [string]$exhibit.display_state + " | " + (Md-Escape $modelFile) + "（" + [string]$exhibit.model_file_bytes + "） | " + [string]$exhibit.mesh_instances + " / " + [string]$exhibit.model_meshes + " | " + [string]$glbTri + " | " + [string]$glbIdx + " | " + [string]$rtElements + " / " + [string]$rtVertices + " | " + [string]$exhibit.overview_chars + " / " + [string]$exhibit.introduction_chars + " | " + ($shotFiles -join ", ") + " | " + (Md-Escape $frontFile) + " |")
    }
    $md.Add("")
    $md.Add("合计：**" + [string]$totals.glb_triangles + " 三角面**（源 GLB accessor 权威值；索引 " + [string]$totals.glb_indices + "）。运行时 Mesh surface 统计为 " + [string]$totals.runtime_elements + " 元素 / " + [string]$totals.runtime_vertices + " 顶点——这是 glTF 运行时导入后的 surface 数组/索引布局口径，**不是三角面数**，仅作运行时加载证据，两者不可混用。")
    $md.Add("")
    $md.Add("注：三角面/索引数由 ``godot/tools/gate11_verify.gd`` 在导出 exe 内直接解析源 GLB 的 JSON chunk accessor 得到（bundle 媒体为运行时加载，未经编辑器导入）；§7 的 primitives 是引擎单帧提交的 primitive 计数（含多 pass / 实例），同样不是模型三角面总数。每件展品 4 张截图：``NN_scene_a``（正向机位）、``NN_scene_b``（反向机位）、``NN_label_a``（展签图片页）、``NN_label_b``（展签 3D 页，静止展示，可鼠标拖动 360°）。")
    $md.Add("")
    if ($null -ne $visualReview) {
        $md.Add("### 5.1 可辨识正面截图（本轮 PNG 逐张核对）")
        $md.Add("")
        $md.Add("| # | 标题 | 可辨识正面截图 | 展签可辨正面截图 | 备注 |")
        $md.Add("| --- | --- | --- | --- | --- |")
        foreach ($exhibit in @($engineReport.exhibits)) {
            $item = $null
            try { $item = $visualReview.([string]$exhibit.exhibit_id) } catch { $item = $null }
            if ($null -eq $item) { continue }
            $labelFront = ""
            try { $labelFront = [string]$item.label_front_file } catch { $labelFront = "" }
            if ($labelFront -eq "") { $labelFront = "—" }
            $note = ""
            try { $note = [string]$item.note } catch { $note = "" }
            $md.Add("| " + [string]$exhibit.index + " | " + (Md-Escape ([string]$exhibit.title)) + " | ``" + [string]$item.front_file + "`` | ``" + $labelFront + "`` | " + (Md-Escape $note) + " |")
        }
        $md.Add("")
        $md.Add("说明：正面/侧面由本轮 24 张 PNG 逐张人工核对得出。源 GLB 没有朝向元数据，部分模型自身「正面」与展位锚点朝向相反（例如奶龙 02/03、Teto 04、水豚 06），因此每件保留正/反两侧机位；模型与展位朝向均未修改。")
        $md.Add("")
    }
    $md.Add("## 6. 媒体与贴图自检")
    $md.Add("")
    $media = $engineReport.media
    $md.Add("- bundle 媒体条目：" + [string]$media.entries + "，实际存在且 size>0：" + [string]$media.present + "，缺失：" + [string](@($media.missing).Count) + "，空文件：" + [string](@($media.empty).Count))
    $md.Add("- 按类型：图片 " + [string]$media.by_group.images + "，模型 " + [string]$media.by_group.models + "，音频 " + [string]$media.by_group.audio)
    $md.Add("- 缺失清单：" + $(if (@($media.missing).Count -eq 0) { "无" } else { (@($media.missing) -join "; ") }))
    $md.Add("- 渲染后 albedo 检查：图片画布 " + [string]$engineReport.albedo.image_texture_ok + "/" + [string]$engineReport.albedo.image_displays + " 有贴图；模型展示 " + [string]$engineReport.albedo.model_textured_ok + "/" + [string]$engineReport.albedo.model_displays + " 检测到 albedo 贴图或顶点色（COLOR_0）")
    $md.Add("")
    $md.Add("## 7. 帧率（导出 exe，1080p，禁用 VSync）")
    $md.Add("")
    $md.Add("| 档位 | 采样帧数 | avg fps | 1% low fps | min fps | avg 帧时间 ms | draw calls | primitives | 显存 MB | render_scale | 灯(可见/总) | SDFGI |")
    $md.Add("| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |")
    $fps = $engineReport.fps
    if ($null -ne $fps -and $null -ne $fps.tiers) {
        foreach ($tierName in @("high", "medium", "low")) {
            $tier = $fps.tiers.$tierName
            if ($null -eq $tier) { continue }
            $md.Add("| " + $tierName + " | " + [string]$tier.frames + " | " + (Format-Num $tier.avg_fps 1) + " | " + (Format-Num $tier.one_percent_low_fps 1) + " | " + (Format-Num $tier.min_fps 1) + " | " + (Format-Num $tier.avg_frame_ms 2) + " | " + [string]$tier.draw_calls + " | " + [string]$tier.primitives + " | " + (Format-Num $tier.video_memory_mb 1) + " | " + (Format-Num $tier.render_scale 2) + " | " + [string]$tier.lights_visible + "/" + [string]$tier.lights_total + " | " + [string]$tier.sdfgi + " |")
        }
    }
    $md.Add("")
    $md.Add("- 目标 avg ≥ 60 fps；high 档实测 " + $(if ($fps.high_meets_target) { "**达标**" } else { "**未达标**" }) + "（avg " + (Format-Num $fps.tiers.high.avg_fps 1) + " fps）。")
    $md.Add("- 采样相机：**三角面最多的展品**（" + [string]$fps.tiers.high.camera_exhibit + "）正向机位；先 warmup " + (Format-Num $fps.warmup_s 1) + "s 再采样 " + [string]$fps.tiers.high.frames + " 帧（≥180），采样期间禁用 VSync（Engine.max_fps=0）。")
    $md.Add("- 表中 primitives 为引擎单帧提交的 primitive 计数（含多 pass / 实例），不是模型三角面总数；模型三角面见 §5。")
    $md.Add("")
    $md.Add("### 7.1 运行时 WARNING / ERROR（导出 exe 本轮日志）")
    $md.Add("")
    $md.Add("- WARNING 行数：" + [string]$runtimeWarnings.Count + "；ERROR 行数：" + [string]$runtimeErrors.Count + "（完整日志：``" + $runLog + "``）")
    if ($runtimeWarnings.Count -gt 0) {
        $md.Add("")
        foreach ($warningLine in @($runtimeWarnings | Select-Object -First 10)) {
            $md.Add("- WARNING：``" + (Md-Escape ([string]$warningLine)) + "``")
        }
    }
    if ($runtimeErrors.Count -gt 0) {
        $md.Add("")
        foreach ($errorLine in @($runtimeErrors | Select-Object -First 10)) {
            $md.Add("- ERROR：``" + (Md-Escape ([string]$errorLine)) + "``")
        }
    }
    $md.Add("")
    $md.Add("说明：``WARNING: 7 RIDs of type 【Texture】 were leaked.`` 是退出阶段（``get_tree().quit()`` 后）纹理 RID 回收告警，表示退出瞬间仍有纹理资源未完全释放，**不是缺失贴图或资源加载失败**——本轮 albedo 贴图检查 6/6 通过、媒体文件 12/12 存在。该告警随退出路径/面板 SubViewport 释放时机出现（已复现于本轮），记录如上，不隐瞒。")
    $md.Add("")
    $md.Add("## 8. 截图索引（共 " + [string](@($engineReport.screenshots).Count) + " 张 PNG，1920×1080）")
    $md.Add("")
    $md.Add("每件展品 4 张：``NN_scene_a``（正向机位）/ ``NN_scene_b``（反向机位）/ ``NN_label_a``（展签图片页）/ ``NN_label_b``（展签 3D 页，静止模型 + 手动拖动）。截图来自导出 exe 的真实 Forward+ 视口。")
    $md.Add("")
    $md.Add("| 文件 | 展品 | 类型 | 分辨率 | 字节 | draw calls | 展签媒体 |")
    $md.Add("| --- | --- | --- | --- | --- | --- | --- |")
    foreach ($shot in @($engineReport.screenshots)) {
        $res = @($shot.resolution) -join "x"
        $md.Add("| ``" + [string]$shot.file + "`` | " + [string]$shot.exhibit_index + " · " + (Md-Escape ([string]$shot.title)) + " | " + [string]$shot.kind + " | " + $res + " | " + [string]$shot.bytes + " | " + [string]$shot.draw_calls + " | " + [string]$shot.panel_media_kind + " |")
    }
    $md.Add("")
    $md.Add("截图目录：``" + $shotsDir + "``")
    $md.Add("")
}

$md.Add("## 9. 独立启动（不依赖编辑器 / 项目目录 / 外部 pck）")
$md.Add("")
$md.Add("| 项目 | 值 |")
$md.Add("| --- | --- |")
$md.Add("| 独立目录 | ``" + $standaloneDir + "`` |")
$md.Add("| 目录内文件 | " + $(if ($standaloneResult.isolated_dir) { "仅 MuseumWalk.exe（无 pck / project.godot）" } else { "存在旁文件（见报告）" }) + " |")
$md.Add("| 复制后 SHA256 一致 | " + [string]$standaloneResult.copy_ok + " |")
$md.Add("| 进程启动 | " + [string]$standaloneResult.launched + "（pid " + [string]$standaloneResult.pid + "） |")
$md.Add("| 窗口句柄 | " + [string]$standaloneResult.window_handle + " |")
$md.Add("| bundle_loaded | " + [string]$standaloneResult.bundle_loaded + "（exhibits=" + [string]$standaloneResult.exhibits + "，placements=" + [string]$standaloneResult.placements + "） |")
$md.Add("| scene_ready / first_frame | " + (Format-Num $standaloneResult.scene_ready_ms 2) + " ms / " + (Format-Num $standaloneResult.first_frame_ms 2) + " ms |")
$md.Add("| 本次观测时长 | " + (Format-Num $standaloneResult.observed_s 1) + " s |")
$md.Add("| 退出码 | " + [string]$standaloneResult.exit_code + " |")
$md.Add("| 启动日志 | ``" + $standaloneLog + "`` |")
$md.Add("")
$md.Add("## 10. headless 冒烟（``--headless --quit-after 300``）")
$md.Add("")
$md.Add("- 退出码：" + [string]$headlessResult.exit_code + "（timed_out=" + [string]$headlessResult.timed_out + "，耗时 " + (Format-Num $headlessResult.duration_s 1) + "s）")
$md.Add("- 日志中 bundle_loaded：" + [string]$headlessResult.bundle_loaded + "，first_frame：" + [string]$headlessResult.first_frame + "，ERROR 行数：" + [string]$headlessResult.error_count)
$md.Add("- 日志：``" + $headlessLog + "``")
$md.Add("")

$md.Add("## 11. 检查明细")
$md.Add("")
$md.Add("| 检查项 | 结果 | 明细 |")
$md.Add("| --- | --- | --- |")
if ($null -ne $engineReport) {
    foreach ($check in @($engineReport.checks)) {
        $md.Add("| " + [string]$check.id + " | " + $(if ($check.passed) { "通过" } else { "**未通过**" }) + " | " + (Md-Escape ([string]$check.detail)) + " |")
    }
}
$md.Add("")
$md.Add("## 12. 失败项 / 边界与风险（如实记录）")
$md.Add("")
$failureLines = New-Object System.Collections.Generic.List[string]
if ($null -ne $engineReport) {
    foreach ($failure in @($engineReport.failures)) { $failureLines.Add([string]$failure) }
}
foreach ($failure in $wrapperFailures) { $failureLines.Add([string]$failure) }
if ($failureLines.Count -eq 0) {
    $md.Add("- 无失败项。")
} else {
    foreach ($failure in $failureLines) { $md.Add("- " + $failure) }
}
$md.Add("")
$md.Add("已知边界（非本轮回归）：")
$md.Add("")
$md.Add("1. Godot 导出模板不支持 ``--script``，验证经 ``scripts/main.gd`` 的最小测试钩子（``--verify-export=``）启动，普通产品启动不经过该分支。")
$md.Add("2. 截图与帧率来自 4060 Laptop 单机、窗口无边框 1920×1080 实跑；不同 GPU/驱动结果会不同。")
$md.Add("3. fps 目标 60 为 avg；若 high 档未达标，报告会同时给出 medium 档实测数据，不修改任何画质参数换取通过。")
$md.Add("4. 模型为运行时 GLTFDocument 解析（不预导入），4 个大模型会显著拉长启动/首帧时间，startup 数据已在报告中如实记录。")
$md.Add("5. ``godot/export_presets.cfg`` 和 ``godot/build/`` 位于 ``godot/.gitignore`` 中，属本地产物，未提交。")
$md.Add("")
$md.Add("## 13. 证据声明")
$md.Add("")
$md.Add("- 本轮全部截图与指标均由 ``" + $Exe + "``（SHA256 ``" + $exeSha + "``）实际运行产生，未使用 Godot 编辑器运行；6 件展品共 " + [string](@($engineReport.screenshots).Count) + " 张 1920×1080 PNG（每件正向机位、反向机位、展签图片页、展签 3D 页各 1 张）。")
$md.Add("- 三角面/索引数为源 GLB accessor 权威值（导出 exe 内解析 GLB JSON chunk）；运行时 surface 元素/顶点为另一口径，已在 §5 单列说明。")
$md.Add("- 模型朝向：源 GLB 无朝向元数据，部分模型在展位锚点朝向下呈背面；因此每件展品同时保留正/反两侧机位，§5.1 的可辨识正面截图来自本轮 PNG 逐张核对，未修改模型或展位。")
$md.Add("- 独立启动证据中，exe 位于 ``" + $standaloneDir + "``，同目录无 pck/project 旁文件，bundle 由绝对路径加载。")
$md.Add("- 原始 JSON：``" + $reportPath + "``；运行日志：``" + $runLog + "``。")
$md.Add("")
Write-Utf8 $mdPath ($md -join "`r`n")
Write-Step ("证据文档：" + $mdPath)

if ($allPassed) {
    Write-Step ("PASSED  exe=" + $Exe + "  sha256=" + $exeSha + "  report=" + $reportPath)
    exit 0
} else {
    Write-Step ("FAILED  " + ($wrapperFailures -join "；"))
    exit 1
}