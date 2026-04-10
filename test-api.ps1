<#
.SYNOPSIS
    测试 CLIProxyAPI ChatGPT API 是否正常工作
.DESCRIPTION
    向本地 CLIProxyAPI 服务发送一个简单请求，验证 ChatGPT API 调用是否成功。
#>

$ApiBase = "http://127.0.0.1:8317"
$ApiKey = "sk-cliproxy-chatgpt"
$Model = "gpt-5"

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  CLIProxyAPI ChatGPT API 测试" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# ----------------------------------------------------------
# 测试 1: 检查服务是否在运行
# ----------------------------------------------------------
Write-Host "[1/2] 检查服务连通性..." -ForegroundColor Yellow
try {
    $models = Invoke-RestMethod -Uri "$ApiBase/v1/models" `
        -Headers @{ "Authorization" = "Bearer $ApiKey" } `
        -Method GET -UseBasicParsing -TimeoutSec 5
    Write-Host "[✓] 服务正常运行！可用模型数: $($models.data.Count)" -ForegroundColor Green

    if ($models.data) {
        Write-Host "    可用模型列表:" -ForegroundColor Gray
        $models.data | ForEach-Object {
            Write-Host "      - $($_.id)" -ForegroundColor DarkGray
        }
    }
} catch {
    Write-Host "[✗] 无法连接到 $ApiBase" -ForegroundColor Red
    Write-Host "    请确保 CLIProxyAPI 服务已启动。" -ForegroundColor Red
    Write-Host "    启动命令: .\cli-proxy-api.exe --config config.yaml" -ForegroundColor Cyan
    exit 1
}

# ----------------------------------------------------------
# 测试 2: 发送 Chat Completion 请求
# ----------------------------------------------------------
Write-Host ""
Write-Host "[2/2] 发送 ChatGPT API 测试请求 (模型: $Model)..." -ForegroundColor Yellow

$body = @{
    model = $Model
    messages = @(
        @{
            role = "user"
            content = "请用一句话介绍你自己。"
        }
    )
    max_tokens = 100
} | ConvertTo-Json -Depth 5

try {
    $response = Invoke-RestMethod -Uri "$ApiBase/v1/chat/completions" `
        -Headers @{
            "Authorization" = "Bearer $ApiKey"
            "Content-Type"  = "application/json"
        } `
        -Method POST -Body $body -UseBasicParsing -TimeoutSec 60

    $reply = $response.choices[0].message.content
    Write-Host "[✓] API 调用成功！" -ForegroundColor Green
    Write-Host ""
    Write-Host "  模型回复:" -ForegroundColor White
    Write-Host "  $reply" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "  Token 用量:" -ForegroundColor Gray
    Write-Host "    Prompt:     $($response.usage.prompt_tokens)" -ForegroundColor DarkGray
    Write-Host "    Completion: $($response.usage.completion_tokens)" -ForegroundColor DarkGray
    Write-Host "    Total:      $($response.usage.total_tokens)" -ForegroundColor DarkGray
} catch {
    Write-Host "[✗] API 调用失败: $($_.Exception.Message)" -ForegroundColor Red
    if ($_.ErrorDetails) {
        Write-Host "    详情: $($_.ErrorDetails.Message)" -ForegroundColor Red
    }
    Write-Host ""
    Write-Host "  可能原因:" -ForegroundColor Yellow
    Write-Host "    1. ChatGPT 账号未登录 → 运行: .\cli-proxy-api.exe --codex-login" -ForegroundColor Gray
    Write-Host "    2. 代理网络问题 → 检查 config.yaml 中的 proxy-url 配置" -ForegroundColor Gray
    Write-Host "    3. 模型名称不正确 → 尝试更换为 gpt-5-codex" -ForegroundColor Gray
}

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  测试完成" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
