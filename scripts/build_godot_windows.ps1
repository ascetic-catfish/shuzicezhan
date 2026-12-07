<#
.SYNOPSIS
    Gate 11 — export the Godot museum visit client to a Windows x86_64 executable.

.DESCRIPTION
    Steps:
      1. Locate the Godot 4.7.2 console binary and the matching export templates
         (%APPDATA%\Godot\export_templates\<version>\) and verify
         windows_release_x86_64.exe is present.
      2. Optionally refresh the resource import cache (--headless --import).
      3. Export with the "Windows Desktop" preset into godot/build/windows/MuseumWalk.exe
         (embedded PCK, release template).
      4. Validate the produced .exe (exists, plausible size) and hash it.
      5. Write godot/build/windows/build_report.json with every measured value and the
         export log's WARNING/ERROR lines. Non-zero exit code on failure.

    This script never claims success for an export that did not produce a valid exe.

.EXAMPLE
    .\scripts\build_godot_windows.ps1
    .\scripts\build_godot_windows.ps1 -Import
#>
param(
    [string]$GodotBin = "",
    [string]$Preset = "Windows Desktop",
    [switch]$Import,
    [switch]$AllowExportErrors
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$godotProject = Join-Path $root "godot"
$exportRel = "build/windows/MuseumWalk.exe"
$outDir = Join-Path $godotProject "build\windows"
$exePath = Join-Path $godotProject "build\windows\MuseumWalk.exe"
$logPath = Join-Path $outDir "export.log"
$reportPath = Join-Path $outDir "build_report.json"
$presetPath = Join-Path $godotProject "export_presets.cfg"
$utf8 = New-Object System.Text.UTF8Encoding($false)

function Write-Step([string]$Message) {
    Write-Host ("[Gate11/build] " + $Message)
}

function Fail([int]$Code, [string]$Message) {
    Write-Host ("[Gate11/build] FAIL: " + $Message) -ForegroundColor Red
    exit $Code
}

# ---------------------------------------------------------------- 1. Godot binary
if (-not $GodotBin) {
    if ($env:GODOT_BIN -and (Test-Path -LiteralPath $env:GODOT_BIN)) {
        $GodotBin = $env:GODOT_BIN
    } else {
        foreach ($candidate in @(
            (Join-Path $root "tools\godot\Godot_v4.7.2-stable_win64_console.exe"),
            (Join-Path $root "tools\godot\Godot_v4.7.2-stable_win64.exe")
        )) {
            if (Test-Path -LiteralPath $candidate) { $GodotBin = $candidate; break }
        }
    }
}
if (-not $GodotBin -or -not (Test-Path -LiteralPath $GodotBin)) {
    Fail 1 "找不到 Godot 4.7.2 可执行文件（设置 GODOT_BIN 或放到 tools\godot\）"
}
$GodotBin = (Resolve-Path -LiteralPath $GodotBin).Path
Write-Step ("Godot: " + $GodotBin)

$versionText = (& $GodotBin --version 2>&1 | Out-String).Trim()
if (-not $versionText) { Fail 1 "无法读取 Godot 版本（--version 无输出）" }
$versionTokens = $versionText -split '\.'
if ($versionTokens.Count -lt 4) { Fail 1 ("Godot 版本字符串无法解析：" + $versionText) }
$templateVersion = ($versionTokens[0..3] -join '.')
Write-Step ("Godot version: " + $versionText + "  -> 模板版本 " + $templateVersion)

# ---------------------------------------------------------------- 2. templates
$templateRoot = Join-Path $env:APPDATA "Godot\export_templates"
$templateDir = Join-Path $templateRoot $templateVersion
$releaseTemplate = Join-Path $templateDir "windows_release_x86_64.exe"
$versionFile = Join-Path $templateDir "version.txt"
if (-not (Test-Path -LiteralPath $templateDir)) {
    Fail 1 ("导出模板目录不存在：" + $templateDir + "（先安装 4.7.2.stable 导出模板）")
}
if (-not (Test-Path -LiteralPath $releaseTemplate)) {
    Fail 1 ("缺少 Windows release 模板：" + $releaseTemplate)
}
$templateFileVersion = ""
if (Test-Path -LiteralPath $versionFile) {
    $templateFileVersion = (Get-Content -LiteralPath $versionFile -Raw).Trim()
}
if ($templateFileVersion -and $templateFileVersion -ne $templateVersion) {
    Fail 1 ("模板 version.txt 不匹配：期望 " + $templateVersion + "，实际 " + $templateFileVersion)
}
$templateSize = (Get-Item -LiteralPath $releaseTemplate).Length
Write-Step ("模板: " + $templateDir + "  version.txt=" + $templateFileVersion + "  windows_release_x86_64.exe=" + $templateSize + " B")

# ---------------------------------------------------------------- 3. preset
if (-not (Test-Path -LiteralPath $presetPath)) {
    Fail 1 ("缺少导出预设：" + $presetPath)
}
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

# ---------------------------------------------------------------- 4. optional import
$importLog = Join-Path $outDir "import.log"
$importExit = -1
$needImport = $Import.IsPresent -or -not (Test-Path -LiteralPath (Join-Path $godotProject ".godot\imported"))
if ($needImport) {
    Write-Step "刷新资源导入缓存（--headless --import）…"
    $importStarted = Get-Date
    $previous = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $importOutput = & $GodotBin @("--headless", "--path", $godotProject, "--import") 2>&1
    $importExit = $LASTEXITCODE
    $ErrorActionPreference = $previous
    $importLines = @($importOutput | ForEach-Object { $_.ToString() })
    [System.IO.File]::WriteAllLines($importLog, $importLines, $utf8)
    Write-Step ("导入完成 exit=" + $importExit + " 用时 " + [math]::Round(((Get-Date) - $importStarted).TotalSeconds, 1) + "s")
    if ($importExit -ne 0) { Fail 2 ("资源导入失败 exit=" + $importExit + "，日志：" + $importLog) }
}

# ---------------------------------------------------------------- 5. export
if (Test-Path -LiteralPath $exePath) { Remove-Item -LiteralPath $exePath -Force }
Write-Step ('导出: --export-release "' + $Preset + '" ' + $exportRel)
$gargs = @("--headless", "--path", $godotProject, "--export-release", $Preset, $exePath)
$commandLine = '"' + $GodotBin + '" ' + (($gargs | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }) -join ' ')
$started = Get-Date
$previous = $ErrorActionPreference
$ErrorActionPreference = "Continue"
$output = & $GodotBin @gargs 2>&1
$exportExit = $LASTEXITCODE
$ErrorActionPreference = $previous
$duration = [math]::Round(((Get-Date) - $started).TotalSeconds, 2)
$lines = @($output | ForEach-Object { $_.ToString() })
[System.IO.File]::WriteAllLines($logPath, $lines, $utf8)
Write-Step ("导出命令 exit=" + $exportExit + " 用时 " + $duration + "s，输出 " + $lines.Count + " 行 -> " + $logPath)

$warnings = @()
$errors = @()
foreach ($line in $lines) {
    $trimmed = $line.Trim()
    if ($trimmed -match '^(WARNING|WARN)\s*:') { $warnings += $trimmed }
    elseif ($trimmed -match '^(ERROR|SCRIPT ERROR|FATAL ERROR)\s*:') { $errors += $trimmed }
}
$maxRecord = 200
$warningRecord = if ($warnings.Count -gt $maxRecord) { $warnings[0..($maxRecord - 1)] } else { $warnings }
$errorRecord = if ($errors.Count -gt $maxRecord) { $errors[0..($maxRecord - 1)] } else { $errors }
Write-Step ("输出 WARNING=" + $warnings.Count + " ERROR=" + $errors.Count)

# ---------------------------------------------------------------- 6. validate artifact
$exeInfo = $null
if (-not (Test-Path -LiteralPath $exePath)) {
    $report = [ordered]@{
        exported_at          = (Get-Date).ToString("o")
        preset               = $Preset
        command              = $commandLine
        godot_bin            = $GodotBin
        godot_version        = $versionText
        template_version     = $templateVersion
        template_dir         = $templateDir
        template_release_size = $templateSize
        exe                  = $exePath
        exe_exists           = $false
        duration_s           = $duration
        export_exit_code     = $exportExit
        output               = [ordered]@{ warnings = $warnings.Count; errors = $errors.Count; warning_lines = $warningRecord; error_lines = $errorRecord; log = $logPath }
        success              = $false
        failure_reason       = "导出命令未生成 exe"
    }
    [System.IO.File]::WriteAllText($reportPath, ($report | ConvertTo-Json -Depth 6), $utf8)
    Fail 4 ("导出未生成 exe：" + $exePath + "（日志 " + $logPath + "）")
}
$exeInfo = Get-Item -LiteralPath $exePath
$hash = (Get-FileHash -LiteralPath $exePath -Algorithm SHA256).Hash
$sizeBytes = $exeInfo.Length
Write-Step ("exe: " + $exePath + "  " + $sizeBytes + " B  sha256=" + $hash)

$failures = @()
if ($exportExit -ne 0) { $failures += ("导出命令 exit=" + $exportExit) }
if ($sizeBytes -lt 50MB) { $failures += ("exe 体积异常偏小：" + $sizeBytes + " B") }
if ($errors.Count -gt 0 -and -not $AllowExportErrors) { $failures += ("导出日志包含 " + $errors.Count + " 条 ERROR") }

$success = ($failures.Count -eq 0)
$failureReason = ""
if (-not $success) { $failureReason = ($failures -join "；") }
$report = [ordered]@{
    exported_at           = (Get-Date).ToString("o")
    preset                = $Preset
    command               = $commandLine
    godot_bin             = $GodotBin
    godot_version         = $versionText
    template_version      = $templateVersion
    template_dir          = $templateDir
    template_release_size = $templateSize
    project               = $godotProject
    preset_file           = $presetPath
    exe                   = $exePath
    exe_relative          = ("godot/" + $exportRel)
    exe_exists            = $true
    size_bytes            = $sizeBytes
    size_mb               = [math]::Round($sizeBytes / 1MB, 2)
    sha256                = $hash
    duration_s            = $duration
    export_exit_code      = $exportExit
    import_exit_code      = $importExit
    embedded_pck          = $true
    architecture          = "x86_64"
    output                = [ordered]@{
        warnings            = $warnings.Count
        errors              = $errors.Count
        warning_lines       = $warningRecord
        error_lines         = $errorRecord
        log                 = $logPath
    }
    success               = $success
    failure_reason        = $failureReason
}
[System.IO.File]::WriteAllText($reportPath, ($report | ConvertTo-Json -Depth 6), $utf8)
Write-Step ("报告: " + $reportPath)

if (-not $success) {
    Fail 5 ("构建失败：" + ($failures -join "；"))
}
Write-Step ("OK exe=" + $exePath + " size=" + $sizeBytes + " sha256=" + $hash)
exit 0