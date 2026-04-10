<#
.SYNOPSIS
    添加新的 ChatGPT (Codex) 账号到 CLIProxyAPI
.DESCRIPTION
    使用无痕浏览器模式登录新账号，避免旧会话干扰。
    登录前后会对比 auth 目录，确认新凭证是否创建成功。
#>

$ErrorActionPreference = "Stop"
$ProjectDir = $PSScriptRoot
$ExePath = Join-Path $ProjectDir "cli-proxy-api.exe"
$ConfigPath = Join-Path $ProjectDir "config.yaml"
$AuthDir = Join-Path $env:USERPROFILE ".cli-proxy-api"

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  添加新 ChatGPT 账号" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# 记录登录前的凭证文件
$beforeFiles = @()
if (Test-Path $AuthDir) {
    $beforeFiles = @(Get-ChildItem $AuthDir -Filter "codex-*.json" -File | Select-Object -ExpandProperty Name)
}

Write-Host "[i] 当前已有凭证文件:" -ForegroundColor Yellow
if ($beforeFiles.Count -eq 0) {
    Write-Host "    (无)" -ForegroundColor Gray
} else {
    foreach ($f in $beforeFiles) {
        Write-Host "    - $f" -ForegroundColor Gray
    }
}
Write-Host ""

# 提示用户
Write-Host "[!] 重要提示:" -ForegroundColor Red
Write-Host "    1. 即将打开浏览器进行 OpenAI 登录" -ForegroundColor White
Write-Host "    2. 请确保登录的是 [另一个] OpenAI 账号" -ForegroundColor White
Write-Host "    3. 如果浏览器自动用了旧账号，请先:" -ForegroundColor White
Write-Host "       a) 访问 https://chatgpt.com 退出登录" -ForegroundColor Gray
Write-Host "       b) 或使用浏览器的无痕/隐私模式手动打开终端显示的 URL" -ForegroundColor Gray
Write-Host ""

Read-Host "按回车键继续..."

Write-Host ""
Write-Host "[*] 正在启动 OAuth 登录..." -ForegroundColor Yellow
Write-Host ""

# 执行 codex-login
$loginArgs = @("--codex-login", "--oauth-callback-port", "18317")
if (Test-Path $ConfigPath) {
    $loginArgs += @("--config", $ConfigPath)
}

& $ExePath @loginArgs

Write-Host ""

# 对比登录后的凭证文件
$afterFiles = @()
if (Test-Path $AuthDir) {
    $afterFiles = @(Get-ChildItem $AuthDir -Filter "codex-*.json" -File | Select-Object -ExpandProperty Name)
}

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  登录结果检查" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

Write-Host "[i] 当前凭证文件:" -ForegroundColor Yellow
foreach ($f in $afterFiles) {
    $isNew = $f -notin $beforeFiles
    if ($isNew) {
        Write-Host "    + $f  [新增!]" -ForegroundColor Green
    } else {
        Write-Host "    - $f" -ForegroundColor Gray
    }
}

$newFiles = @($afterFiles | Where-Object { $_ -notin $beforeFiles })
$totalAccounts = $afterFiles.Count

Write-Host ""
if ($newFiles.Count -gt 0) {
    Write-Host "[✓] 成功添加 $($newFiles.Count) 个新账号！" -ForegroundColor Green
    Write-Host "    当前共有 $totalAccounts 个 Codex 账号。" -ForegroundColor White
    Write-Host "    重启 CLIProxyAPI 后将自动使用 round-robin 负载均衡。" -ForegroundColor White
} else {
    Write-Host "[!] 未检测到新账号。可能的原因:" -ForegroundColor Red
    Write-Host "    1. 登录了已有的同一个账号 (检查邮箱是否一致)" -ForegroundColor White
    Write-Host "    2. 登录过程被取消或失败" -ForegroundColor White
    Write-Host ""
    Write-Host "    已有账号的邮箱:" -ForegroundColor Yellow
    foreach ($f in $afterFiles) {
        # 从文件名提取邮箱: codex-{email}-{plan}.json
        if ($f -match "^codex-(.+)-(free|plus|pro|team)\.json$") {
            Write-Host "      $($Matches[1])" -ForegroundColor Gray
        } else {
            Write-Host "      $f" -ForegroundColor Gray
        }
    }
    Write-Host ""
    Write-Host "    解决方案:" -ForegroundColor Yellow
    Write-Host "    1. 先在浏览器中访问 https://chatgpt.com 并退出当前账号" -ForegroundColor White
    Write-Host "    2. 再次运行此脚本" -ForegroundColor White

    # 检查文件是否被更新了(同一个账号重新登录)
    foreach ($f in $afterFiles) {
        $filePath = Join-Path $AuthDir $f
        $lastWrite = (Get-Item $filePath).LastWriteTime
        $now = Get-Date
        $diff = ($now - $lastWrite).TotalSeconds
        if ($diff -lt 30) {
            Write-Host ""
            Write-Host "    [!] 检测到 $f 刚被更新 (${diff}秒前)" -ForegroundColor Yellow
            Write-Host "        说明你登录的仍然是同一个账号!" -ForegroundColor Yellow
        }
    }
}

Write-Host ""
