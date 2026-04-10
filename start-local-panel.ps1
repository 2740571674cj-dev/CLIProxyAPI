$panelDir = Join-Path $PSScriptRoot "local-panel"

function Resolve-PythonLauncher {
    foreach ($candidate in @("python", "py")) {
        $command = Get-Command $candidate -ErrorAction SilentlyContinue
        if ($command) {
            return $command.Name
        }
    }

    throw "Python was not found. Please install Python or add python/py to PATH."
}

$pythonLauncher = Resolve-PythonLauncher
$panelArgs = if ($pythonLauncher -eq "py") { @("-3", "-B", "server.py") } else { @("-B", "server.py") }

Start-Process -FilePath $pythonLauncher -ArgumentList $panelArgs -WorkingDirectory $panelDir | Out-Null
Write-Output "Local panel started at http://127.0.0.1:8320"
