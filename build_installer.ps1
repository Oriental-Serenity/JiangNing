# ApexFast 自动打包脚本
# 功能：编译 Flutter Windows Release → 生成 Inno Setup 安装包
# 用法：右键 → 使用 PowerShell 运行，或在终端执行 .\build_installer.ps1

$ErrorActionPreference = "Stop"

# 配置
$ProjectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$InnoScript = Join-Path $ProjectRoot "windows_installer.iss"
$InnoOutput = Join-Path $ProjectRoot "installer"

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  ApexFast 自动打包" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# 步骤 1：检查 Flutter
Write-Host "[1/3] 检查 Flutter 环境..." -ForegroundColor Yellow
try {
    $flutterVersion = flutter --version 2>&1 | Select-Object -First 1
    Write-Host "  Flutter: $flutterVersion" -ForegroundColor Green
} catch {
    Write-Host "  错误：未找到 Flutter，请先安装并配置环境变量" -ForegroundColor Red
    Read-Host "按回车键退出"
    exit 1
}

# 步骤 2：编译 Release
Write-Host ""
Write-Host "[2/3] 编译 Flutter Windows Release..." -ForegroundColor Yellow
Set-Location $ProjectRoot
flutter build windows
if ($LASTEXITCODE -ne 0) {
    Write-Host ""
    Write-Host "  错误：Flutter 编译失败" -ForegroundColor Red
    Read-Host "按回车键退出"
    exit 1
}
Write-Host "  Release 编译完成" -ForegroundColor Green

# 步骤 3：检查 Inno Setup 脚本
Write-Host ""
Write-Host "[3/3] 生成 Inno Setup 安装包..." -ForegroundColor Yellow
if (-not (Test-Path $InnoScript)) {
    Write-Host "  错误：未找到安装脚本 $InnoScript" -ForegroundColor Red
    Read-Host "按回车键退出"
    exit 1
}

# 查找 iscc.exe（优先 PATH，其次默认安装路径）
$iscc = Get-Command "iscc" -ErrorAction SilentlyContinue
if (-not $iscc) {
    $possiblePaths = @(
        "C:\Program Files (x86)\Inno Setup 6\ISCC.exe",
        "C:\Program Files\Inno Setup 6\ISCC.exe",
        "C:\Program Files (x86)\Inno Setup 5\ISCC.exe"
    )
    foreach ($p in $possiblePaths) {
        if (Test-Path $p) {
            $iscc = [PSCustomObject]@{ Source = $p }
            break
        }
    }
}

if (-not $iscc) {
    Write-Host "  错误：未找到 Inno Setup (ISCC.exe)" -ForegroundColor Red
    Write-Host "  请从 https://jrsoftware.org/isdl.php 下载安装" -ForegroundColor Yellow
    Read-Host "按回车键退出"
    exit 1
}

$isccPath = $iscc.Source
Write-Host "  使用: $isccPath" -ForegroundColor Gray

& $isccPath $InnoScript
if ($LASTEXITCODE -ne 0) {
    Write-Host ""
    Write-Host "  错误：Inno Setup 编译失败" -ForegroundColor Red
    Read-Host "按回车键退出"
    exit 1
}

# 完成
Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "  打包完成！" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host ""

# 列出生成的安装包
if (Test-Path $InnoOutput) {
    $installers = Get-ChildItem $InnoOutput -Filter "*.exe" | Sort-Object LastWriteTime -Descending
    if ($installers) {
        Write-Host "生成的安装包：" -ForegroundColor Cyan
        foreach ($f in $installers) {
            $sizeMB = [math]::Round($f.Length / 1MB, 2)
            Write-Host "  $($f.Name)  ($($sizeMB) MB)" -ForegroundColor White
        }
        Write-Host ""
        Write-Host "所在目录: $InnoOutput" -ForegroundColor Gray
        # 打开输出目录
        Write-Host ""
        $open = Read-Host "是否打开输出目录? (Y/n)"
        if ($open -ne "n" -and $open -ne "N") {
            explorer.exe $InnoOutput
        }
    }
}

Write-Host ""
