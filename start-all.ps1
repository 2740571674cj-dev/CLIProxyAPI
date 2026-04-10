$ErrorActionPreference = "Stop"

$ProjectDir = $PSScriptRoot
$BackendExe = Join-Path $ProjectDir "cli-proxy-api.exe"
$ConfigPath = Join-Path $ProjectDir "config.yaml"
$PanelDir = Join-Path $ProjectDir "local-panel"
$PanelScript = Join-Path $PanelDir "server.py"
$BackendUrl = "http://127.0.0.1:8317"
$PanelUrl = "http://127.0.0.1:8320"

function Test-LocalPortListening {
    param(
        [Parameter(Mandatory = $true)]
        [int]$Port
    )

    try {
        return $null -ne (Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction Stop | Select-Object -First 1)
    } catch {
        return $false
    }
}

function Wait-LocalPort {
    param(
        [Parameter(Mandatory = $true)]
        [int]$Port,
        [Parameter(Mandatory = $true)]
        [string]$Name,
        [int]$Retries = 20,
        [int]$DelayMs = 500
    )

    for ($index = 0; $index -lt $Retries; $index++) {
        if (Test-LocalPortListening -Port $Port) {
            return
        }
        Start-Sleep -Milliseconds $DelayMs
    }

    throw "$Name startup timed out. Please check the related process."
}

function Resolve-PythonLauncher {
    foreach ($candidate in @("python", "py")) {
        $command = Get-Command $candidate -ErrorAction SilentlyContinue
        if ($command) {
            return $command.Name
        }
    }

    throw "Python was not found. Please install Python or add python/py to PATH."
}

if (-not (Test-Path $BackendExe)) {
    throw "Backend executable not found: $BackendExe"
}

if (-not (Test-Path $PanelScript)) {
    throw "Panel script not found: $PanelScript"
}

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  CLIProxyAPI One-Click Startup" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

$backendStarted = $false
if (Test-LocalPortListening -Port 8317) {
    Write-Host "[=] Backend already running: $BackendUrl" -ForegroundColor Yellow
} else {
    $backendArgs = @()
    if (Test-Path $ConfigPath) {
        $backendArgs += @("--config", $ConfigPath)
    }

    Start-Process -FilePath $BackendExe -ArgumentList $backendArgs -WorkingDirectory $ProjectDir | Out-Null
    Wait-LocalPort -Port 8317 -Name "CLIProxyAPI backend"
    $backendStarted = $true
    Write-Host "[OK] Backend started: $BackendUrl" -ForegroundColor Green
}

$panelStarted = $false
if (Test-LocalPortListening -Port 8320) {
    Write-Host "[=] Local panel already running: $PanelUrl" -ForegroundColor Yellow
} else {
    $pythonLauncher = Resolve-PythonLauncher
    $panelArgs = if ($pythonLauncher -eq "py") { @("-3", "-B", "server.py") } else { @("-B", "server.py") }

    Start-Process -FilePath $pythonLauncher -ArgumentList $panelArgs -WorkingDirectory $PanelDir | Out-Null
    Wait-LocalPort -Port 8320 -Name "Local panel"
    $panelStarted = $true
    Write-Host "[OK] Local panel started: $PanelUrl" -ForegroundColor Green
}

Write-Host ""
Write-Host "Backend URL: $BackendUrl" -ForegroundColor White
Write-Host "Panel URL:   $PanelUrl" -ForegroundColor White
Write-Host "Client API Key: sk-cliproxy-chatgpt" -ForegroundColor White
Write-Host ""

if ($backendStarted -or $panelStarted) {
    Write-Host "Opening local panel..." -ForegroundColor Gray
    Start-Process $PanelUrl | Out-Null
} else {
    Write-Host "Both services are already running. Open the local panel directly." -ForegroundColor Gray
}
