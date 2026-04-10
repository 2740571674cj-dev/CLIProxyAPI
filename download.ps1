$out = "e:\CLIProxyAPI\CLIProxyAPI.zip"
$mirrors = @(
    "https://mirror.ghproxy.com/https://github.com/router-for-me/CLIProxyAPI/releases/download/v6.8.55/CLIProxyAPI_6.8.55_windows_amd64.zip",
    "https://ghfast.top/https://github.com/router-for-me/CLIProxyAPI/releases/download/v6.8.55/CLIProxyAPI_6.8.55_windows_amd64.zip",
    "https://gh-proxy.com/https://github.com/router-for-me/CLIProxyAPI/releases/download/v6.8.55/CLIProxyAPI_6.8.55_windows_amd64.zip",
    "https://github.com/router-for-me/CLIProxyAPI/releases/download/v6.8.55/CLIProxyAPI_6.8.55_windows_amd64.zip"
)
$success = $false
foreach ($url in $mirrors) {
    Write-Host "Trying: $url"
    try {
        Invoke-WebRequest -Uri $url -OutFile $out -UseBasicParsing -TimeoutSec 60
        $size = (Get-Item $out).Length
        if ($size -gt 1000000) {
            Write-Host "OK! Size: $([math]::Round($size/1MB, 2)) MB"
            $success = $true
            break
        } else {
            Write-Host "Too small, skip"
            Remove-Item $out -Force -ErrorAction SilentlyContinue
        }
    } catch {
        Write-Host "Failed: $($_.Exception.Message)"
        Remove-Item $out -Force -ErrorAction SilentlyContinue
    }
}
if ($success) {
    Write-Host "Extracting..."
    Expand-Archive -Path $out -DestinationPath "e:\CLIProxyAPI" -Force
    Remove-Item $out -Force
    if (Test-Path "e:\CLIProxyAPI\cli-proxy-api.exe") {
        Write-Host "DOWNLOAD_OK"
    } else {
        Get-ChildItem "e:\CLIProxyAPI" -Recurse -Filter "*.exe" | ForEach-Object { Write-Host "Found: $($_.FullName)" }
        Write-Host "CHECK_FILES"
    }
} else {
    Write-Host "ALL_MIRRORS_FAILED"
}
