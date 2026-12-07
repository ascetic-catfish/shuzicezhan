<#
.SYNOPSIS
    单座 Godot 场馆预览入口（一次只打开一座）。

.DESCRIPTION
    Gate 4 的六座场馆是彼此独立的场景，产品内没有窗口内场馆切换器；
    因此每座场馆各有一个预览入口：scripts\run_godot_preview_<venue>.bat。
    双击对应 .bat 即可打开该场馆；也可以直接调用本脚本：

        .\scripts\preview_venue.ps1 -Venue modern
        .\scripts\preview_venue.ps1 -Venue modern -Check

    -Check 只校验 Godot、测试包与场景，不打开窗口，便于确认入口可用。

.PARAMETER Venue
    chinese（中华传统）、modern（现代简约）、tech（科技沉浸）、
    gallery（艺术画廊）、campus（校园文化）、museum（博物馆纪实，Gate 3 基线）。

.PARAMETER Quality
    high / medium / low；进入窗口后也可以按 F2 切换。

.PARAMETER Check
    只做就绪检查，不启动 Godot 窗口。

.EXAMPLE
    .\scripts\preview_venue.ps1 -Venue campus

.EXAMPLE
    .\scripts\preview_venue.ps1 -Venue museum -Check
#>
param(
    [ValidateSet("chinese", "modern", "tech", "gallery", "campus", "museum")]
    [string]$Venue = "chinese",
    [ValidateSet("high", "medium", "low")]
    [string]$Quality = "high",
    [switch]$Check
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot

# 每座场馆：显示名、英文名、本地测试包目录、使用的运行器。
# 测试包是预览用的本地 fixture（data/exports，gitignored），不是生产库内容。
$entries = @{
    chinese = @{
        Name    = "中华传统 · 山水庭院"
        English = "Courtyard of Mountains and Water"
        Bundle  = "gate4_chinese"
        Runner  = "gate4"
    }
    modern = @{
        Name    = "现代简约 · 光与体量"
        English = "Modern Volumes"
        Bundle  = "gate4_modern"
        Runner  = "gate4"
    }
    tech = @{
        Name    = "科技沉浸馆"
        English = "Immersive Tech Pavilion"
        Bundle  = "gate4_tech"
        Runner  = "gate4"
    }
    gallery = @{
        Name    = "艺术画廊 · 白盒与内院"
        English = "Gallery of White Cubes"
        Bundle  = "gate4_gallery"
        Runner  = "gate4"
    }
    campus = @{
        Name    = "校园文化馆"
        English = "Campus Culture Hall"
        Bundle  = "gate4_campus"
        Runner  = "gate4"
    }
    museum = @{
        Name    = "博物馆纪实（Gate 3 基线）"
        English = "Museum of Memory"
        Bundle  = "b1fe5fc2b66243e8b6f5c1a7b31d2676"
        Runner  = "gate3"
    }
}

function Find-Godot {
    if ($env:GODOT_BIN -and (Test-Path -LiteralPath $env:GODOT_BIN)) { return (Resolve-Path -LiteralPath $env:GODOT_BIN).Path }
    foreach ($candidate in @(
        (Join-Path $root "tools\godot\Godot_v4.7.2-stable_win64_console.exe"),
        (Join-Path $root "tools\godot\Godot_v4.7.2-stable_win64.exe")
    )) {
        if (Test-Path -LiteralPath $candidate) { return $candidate }
    }
    $command = Get-Command godot -ErrorAction SilentlyContinue
    if ($command) { return $command.Source }
    throw "找不到 Godot 4.7.2：请设置 GODOT_BIN，或把 Godot 可执行文件放进 tools\godot\ 目录。"
}

$entry = $entries[$Venue]
$bundleDir = Join-Path $root ("data\exports\" + $entry.Bundle)
$bundleManifest = Join-Path $bundleDir "exhibition.json"
$venueManifest = Join-Path $bundleDir "venue.json"

Write-Host ""
Write-Host "  场馆预览 · $($entry.Name)" -ForegroundColor Cyan
Write-Host "  $($entry.English)  |  入口 $Venue  |  画质 $Quality" -ForegroundColor DarkGray

try {
    # 测试包缺失时：五馆可以自动重建；博物馆基线包来自 Gate 2 测试包，明确提示。
    if (-not (Test-Path -LiteralPath $bundleManifest)) {
        if ($Check) {
            if ($entry.Runner -eq "gate4") {
                throw "缺少测试包：$bundleManifest。先运行 scripts\run_godot_gate4.bat bundles。"
            }
            throw "缺少博物馆基线测试包：$bundleManifest。先运行 scripts\prepare_gate2_test_bundles.bat。"
        }
        if ($entry.Runner -eq "gate4") {
            Write-Host "  未找到测试包，正在生成 Gate 4 测试包…" -ForegroundColor Yellow
            & (Join-Path $root "scripts\run_godot_gate4.ps1") bundles
            if (-not (Test-Path -LiteralPath $bundleManifest)) { throw "测试包生成失败：$bundleManifest" }
        } else {
            throw "缺少博物馆基线测试包：$bundleManifest。先运行 scripts\prepare_gate2_test_bundles.bat。"
        }
    }

    $godot = Find-Godot
    $venueSpec = Get-Content -LiteralPath $venueManifest -Raw -Encoding UTF8 | ConvertFrom-Json
    $scene = [string]$venueSpec.scene
    if (-not $scene) { throw "测试包 venue.json 缺少 scene 字段：$venueManifest" }
    $scenePath = Join-Path $root ("godot\" + $scene.Replace("res://", "").Replace("/", "\"))
    if (-not (Test-Path -LiteralPath $scenePath)) { throw "场馆场景不存在：$scenePath（检查 Godot 工程是否完整）" }

    if ($Check) {
        Write-Host "  Godot ：$godot"
        Write-Host "  测试包：$bundleManifest"
        Write-Host "  场景  ：$scene"
        Write-Host "  结果  ：OK（-Check 只校验，不打开窗口）" -ForegroundColor Green
        exit 0
    }

    Write-Host "  点击窗口捕获鼠标；W A S D 移动、Shift 加速、鼠标转向、Esc 释放。" -ForegroundColor DarkGray
    Write-Host "  准星对准展台点击或按 E 打开 3D 展签；F1 帮助、F2 画质、F3 锚点、F4 性能、M 静音。" -ForegroundColor DarkGray
    Write-Host "  关闭窗口即退出本场馆；六座场馆各自独立，没有窗口内切换。" -ForegroundColor DarkGray
    Write-Host ""

    if ($entry.Runner -eq "gate4") {
        & (Join-Path $root "scripts\run_godot_gate4.ps1") play -Venue $Venue -Quality $Quality
    } else {
        & (Join-Path $root "scripts\run_godot_gate3.ps1") play -Bundle $bundleManifest -Quality $Quality
    }
    exit $LASTEXITCODE
}
catch {
    Write-Host ""
    Write-Host "  [预览启动失败] $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
