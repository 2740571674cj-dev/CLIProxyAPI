$ErrorActionPreference = "Stop"

$authDir = Join-Path $env:USERPROFILE ".cli-proxy-api"
$logPath = Join-Path $env:TEMP "cliproxy-oauth-monitor.log"
$mgmtKey = "gZLRUmHHbBDaw3Wx4ka3MGi8xOZwZU0R"
$headers = @{
    Authorization = "Bearer $mgmtKey"
    "X-Management-Key" = $mgmtKey
}

if (Test-Path $logPath) {
    Remove-Item $logPath -Force
}

function Write-Log {
    param([string]$Message)
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss.fff"
    Add-Content -Path $logPath -Value "[$timestamp] $Message"
}

Write-Log "Monitor started."
Write-Log "Auth dir: $authDir"

$knownFiles = @{}
if (Test-Path $authDir) {
    Get-ChildItem $authDir -Filter "codex-*.json" -File | ForEach-Object {
        $knownFiles[$_.FullName] = @{
            LastWriteTime = $_.LastWriteTimeUtc
            Length = $_.Length
        }
        Write-Log "Existing file: $($_.Name) | $($_.Length) bytes | $($_.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'))"
    }
}

for ($i = 0; $i -lt 240; $i++) {
    if (Test-Path $authDir) {
        $currentFiles = Get-ChildItem $authDir -Filter "codex-*.json" -File
        foreach ($file in $currentFiles) {
            if (-not $knownFiles.ContainsKey($file.FullName)) {
                Write-Log "NEW FILE: $($file.Name) | $($file.Length) bytes"
                $knownFiles[$file.FullName] = @{
                    LastWriteTime = $file.LastWriteTimeUtc
                    Length = $file.Length
                }
                try {
                    $content = Get-Content $file.FullName -Raw -Encoding utf8 | ConvertFrom-Json
                    Write-Log "NEW FILE EMAIL: $($content.email)"
                } catch {
                    Write-Log "NEW FILE PARSE ERROR: $($_.Exception.Message)"
                }
            } else {
                $previous = $knownFiles[$file.FullName]
                if ($previous.LastWriteTime -ne $file.LastWriteTimeUtc -or $previous.Length -ne $file.Length) {
                    Write-Log "UPDATED FILE: $($file.Name) | $($file.Length) bytes | $($file.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'))"
                    $knownFiles[$file.FullName] = @{
                        LastWriteTime = $file.LastWriteTimeUtc
                        Length = $file.Length
                    }
                    try {
                        $content = Get-Content $file.FullName -Raw -Encoding utf8 | ConvertFrom-Json
                        Write-Log "UPDATED FILE EMAIL: $($content.email)"
                    } catch {
                        Write-Log "UPDATED FILE PARSE ERROR: $($_.Exception.Message)"
                    }
                }
            }
        }
    }

    try {
        $payload = Invoke-RestMethod -UseBasicParsing -Headers $headers -Uri "http://127.0.0.1:8317/v0/management/auth-files"
        $codexFiles = @($payload.files | Where-Object { $_.provider -eq "codex" -or $_.type -eq "codex" })
        $summary = $codexFiles | ForEach-Object { "{0}|{1}|{2}" -f ($_.name), ($_.email), ($_.updated_at) }
        Write-Log ("AUTH-FILES: " + ($summary -join " || "))
    } catch {
        Write-Log "AUTH-FILES ERROR: $($_.Exception.Message)"
    }

    Start-Sleep -Seconds 1
}

Write-Log "Monitor finished."
