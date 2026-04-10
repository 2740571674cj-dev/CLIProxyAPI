<#
.SYNOPSIS
    CLIProxyAPI 一键部署脚本 (Windows)
.DESCRIPTION
    自动下载最新版 CLIProxyAPI，配置 ChatGPT (OpenAI Codex) 代理服务。
    完成后可通过 OpenAI 兼容 API 调用 ChatGPT 模型。
.NOTES
    项目地址: https://github.com/router-for-me/CLIProxyAPI
    文档地址: https://help.router-for.me/cn/
#>

$ErrorActionPreference = "Stop"
$ProjectDir = $PSScriptRoot
$ExeName = "cli-proxy-api.exe"
$ExePath = Join-Path $ProjectDir $ExeName

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  CLIProxyAPI 部署脚本 (ChatGPT API)" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# ============================================================
# 步骤 1: 检查/下载 CLIProxyAPI 可执行文件
# ============================================================
if (Test-Path $ExePath) {
    Write-Host "[✓] 已检测到 $ExeName，跳过下载。" -ForegroundColor Green
} else {
    Write-Host "[1/3] 正在获取最新版本信息..." -ForegroundColor Yellow

    try {
        $releaseInfo = Invoke-RestMethod -Uri "https://api.github.com/repos/router-for-me/CLIProxyAPI/releases/latest" -UseBasicParsing
        $version = $releaseInfo.tag_name
        Write-Host "       最新版本: $version" -ForegroundColor Gray

        # 根据系统架构选择下载文件
        $arch = if ([Environment]::Is64BitOperatingSystem) {
            if ($env:PROCESSOR_ARCHITECTURE -eq "ARM64") { "arm64" } else { "amd64" }
        } else {
            "amd64"
        }

        $assetName = "CLIProxyAPI_$($version.TrimStart('v'))_windows_${arch}.zip"
        $asset = $releaseInfo.assets | Where-Object { $_.name -eq $assetName }

        if (-not $asset) {
            Write-Host "[!] 未找到匹配的下载文件: $assetName" -ForegroundColor Red
            Write-Host "    请手动从以下地址下载:" -ForegroundColor Red
            Write-Host "    https://github.com/router-for-me/CLIProxyAPI/releases/latest" -ForegroundColor Cyan
            exit 1
        }

        $downloadUrl = $asset.browser_download_url
        $zipPath = Join-Path $ProjectDir $assetName

        Write-Host "       正在下载: $assetName ..." -ForegroundColor Yellow
        Invoke-WebRequest -Uri $downloadUrl -OutFile $zipPath -UseBasicParsing

        Write-Host "       正在解压..." -ForegroundColor Yellow
        Expand-Archive -Path $zipPath -DestinationPath $ProjectDir -Force
        Remove-Item $zipPath -Force

        if (Test-Path $ExePath) {
            Write-Host "[✓] 下载并解压完成！" -ForegroundColor Green
        } else {
            Write-Host "[!] 解压后未找到 $ExeName，请检查解压内容。" -ForegroundColor Red
            exit 1
        }
    }
    catch {
        Write-Host "[!] 下载失败: $($_.Exception.Message)" -ForegroundColor Red
        Write-Host "    请手动从以下地址下载:" -ForegroundColor Red
        Write-Host "    https://github.com/router-for-me/CLIProxyAPI/releases/latest" -ForegroundColor Cyan
        Write-Host "    将 zip 解压到 $ProjectDir 目录即可。" -ForegroundColor Gray
        exit 1
    }
}

# ============================================================
# 步骤 2: ChatGPT (OpenAI Codex) OAuth 登录
# ============================================================
Write-Host ""
Write-Host "[2/3] ChatGPT 账号登录 (OAuth)" -ForegroundColor Yellow
Write-Host "       即将打开浏览器进行 OpenAI 登录授权..." -ForegroundColor Gray
Write-Host "       如果浏览器没有自动打开，请手动访问终端显示的 URL。" -ForegroundColor Gray
Write-Host ""

$configPath = Join-Path $ProjectDir "config.yaml"
$loginArgs = @("--codex-login", "--oauth-callback-port", "18317")
if (Test-Path $configPath) {
    $loginArgs += @("--config", $configPath)
}

Write-Host "       运行: $ExePath $($loginArgs -join ' ')" -ForegroundColor DarkGray
Write-Host ""

# 执行登录
& $ExePath @loginArgs

if ($LASTEXITCODE -ne 0) {
    Write-Host "[!] 登录可能未成功，请稍后使用以下命令重试:" -ForegroundColor Red
    Write-Host "    $ExePath --codex-login" -ForegroundColor Cyan
}

Write-Host ""
Write-Host "[✓] 登录流程完成！" -ForegroundColor Green

# ============================================================
# 步骤 3: 启动 API 服务
# ============================================================
Write-Host ""
Write-Host "[3/3] 启动 CLIProxyAPI 服务..." -ForegroundColor Yellow
Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  服务信息:" -ForegroundColor White
Write-Host "  API 地址:  http://127.0.0.1:8317" -ForegroundColor White
Write-Host "  API 密钥:  sk-cliproxy-chatgpt" -ForegroundColor White
Write-Host "  模型名称:  gpt-5 / gpt-5-codex" -ForegroundColor White
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "  使用示例 (curl):" -ForegroundColor Gray
Write-Host '  curl http://127.0.0.1:8317/v1/chat/completions \' -ForegroundColor DarkGray
Write-Host '    -H "Authorization: Bearer sk-cliproxy-chatgpt" \' -ForegroundColor DarkGray
Write-Host '    -H "Content-Type: application/json" \' -ForegroundColor DarkGray
Write-Host '    -d "{\"model\":\"gpt-5\",\"messages\":[{\"role\":\"user\",\"content\":\"Hello\"}]}"' -ForegroundColor DarkGray
Write-Host ""
Write-Host "  按 Ctrl+C 可停止服务。" -ForegroundColor Gray
Write-Host ""

$startArgs = @()
if (Test-Path $configPath) {
    $startArgs += @("--config", $configPath)
}

& $ExePath @startArgs
