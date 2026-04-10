from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import csv
import json
import urllib.request
import os
import shutil
import subprocess
import tempfile
import time
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parent
HOST = "127.0.0.1"
PORT = 8320
CALLBACK_PORT = 1455
TEMP_PROFILE_PREFIXES = ("cliproxy-edge-", "cliproxy-chrome-")
ANTIGRAVITY_BRIDGE_DIR = Path(r"E:\最新测试项目\AntigravityAPI")


def find_browser_exe(name: str) -> str | None:
    command = shutil.which(name)
    if command:
        return command

    candidates = {
        "msedge": [
            Path(r"C:\Program Files\Microsoft\Edge\Application\msedge.exe"),
            Path(r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"),
        ],
        "chrome": [
            Path(r"C:\Program Files\Google\Chrome\Application\chrome.exe"),
            Path(r"C:\Program Files (x86)\Google\Chrome\Application\chrome.exe"),
        ],
    }

    for path in candidates.get(name, []):
        if path.exists():
            return str(path)
    return None


def open_url(payload: dict) -> tuple[int, dict]:
    url = str(payload.get("url") or "").strip()
    mode = str(payload.get("mode") or "default").strip()

    parsed = urlparse(url)
    if parsed.scheme not in {"http", "https"}:
        return 400, {"ok": False, "error": "Only http/https URLs are allowed."}

    if mode == "edge-inprivate":
        edge = find_browser_exe("msedge")
        if not edge:
            return 404, {"ok": False, "error": "Microsoft Edge was not found on this machine."}
        subprocess.Popen([edge, "--inprivate", url], cwd=str(ROOT))
        return 200, {"ok": True, "message": "Opened in Edge InPrivate."}

    if mode == "edge-fresh":
        edge = find_browser_exe("msedge")
        if not edge:
            return 404, {"ok": False, "error": "Microsoft Edge was not found on this machine."}
        profile_dir = tempfile.mkdtemp(prefix="cliproxy-edge-")
        subprocess.Popen([edge, f"--user-data-dir={profile_dir}", "--new-window", "--no-first-run", url], cwd=str(ROOT))
        return 200, {"ok": True, "message": "Opened in Edge with a fresh temporary profile."}

    if mode == "chrome-incognito":
        chrome = find_browser_exe("chrome")
        if not chrome:
            return 404, {"ok": False, "error": "Google Chrome was not found on this machine."}
        subprocess.Popen([chrome, "--incognito", url], cwd=str(ROOT))
        return 200, {"ok": True, "message": "Opened in Chrome incognito."}

    if mode == "chrome-fresh":
        chrome = find_browser_exe("chrome")
        if not chrome:
            return 404, {"ok": False, "error": "Google Chrome was not found on this machine."}
        profile_dir = tempfile.mkdtemp(prefix="cliproxy-chrome-")
        subprocess.Popen([chrome, f"--user-data-dir={profile_dir}", "--new-window", "--no-first-run", url], cwd=str(ROOT))
        return 200, {"ok": True, "message": "Opened in Chrome with a fresh temporary profile."}

    os.startfile(url)
    return 200, {"ok": True, "message": "Opened in the default browser."}


def cleanup_temp_profiles() -> None:
    temp_root = Path(tempfile.gettempdir())
    cutoff = time.time() - 24 * 60 * 60
    for child in temp_root.iterdir():
        if not child.is_dir():
            continue
        if not any(child.name.startswith(prefix) for prefix in TEMP_PROFILE_PREFIXES):
            continue
        try:
            if child.stat().st_mtime < cutoff:
                shutil.rmtree(child, ignore_errors=True)
        except OSError:
            continue


def get_windows_process_info(pid: int) -> dict:
    info = {"pid": pid, "name": "", "command_line": ""}
    if pid <= 0:
        return info

    try:
        result = subprocess.run(
            ["tasklist", "/fo", "csv", "/nh", "/fi", f"PID eq {pid}"],
            capture_output=True,
            text=True,
            check=False,
            encoding="utf-8",
            errors="ignore",
        )
        rows = [row for row in csv.reader(result.stdout.splitlines()) if row]
        if rows and rows[0][0] != "INFO:":
            info["name"] = rows[0][0]
    except OSError:
        pass

    try:
        result = subprocess.run(
            [
                "powershell",
                "-NoProfile",
                "-Command",
                (
                    f"$p = Get-CimInstance Win32_Process -Filter \"ProcessId = {pid}\" "
                    "| Select-Object -ExpandProperty CommandLine; "
                    "if ($p) { $p }"
                ),
            ],
            capture_output=True,
            text=True,
            check=False,
            encoding="utf-8",
            errors="ignore",
        )
        info["command_line"] = result.stdout.strip()
    except OSError:
        pass

    return info


def get_listening_tcp_ports(port: int) -> list[dict]:
    listeners: list[dict] = []
    try:
        result = subprocess.run(
            ["netstat", "-ano", "-p", "tcp"],
            capture_output=True,
            text=True,
            check=False,
            encoding="utf-8",
            errors="ignore",
        )
    except OSError:
        return listeners

    seen: set[tuple[str, int]] = set()
    needle = f":{port}"
    for raw_line in result.stdout.splitlines():
        line = raw_line.strip()
        if not line.startswith("TCP") or needle not in line or "LISTENING" not in line:
            continue
        parts = line.split()
        if len(parts) < 5:
            continue
        local_address = parts[1]
        try:
            pid = int(parts[-1])
        except ValueError:
            continue
        key = (local_address, pid)
        if key in seen:
            continue
        seen.add(key)
        process = get_windows_process_info(pid)
        listeners.append(
            {
                "local_address": local_address,
                "pid": pid,
                "name": process["name"],
                "command_line": process["command_line"],
            }
        )
    return listeners


def callback_port_status() -> tuple[int, dict]:
    listeners = get_listening_tcp_ports(CALLBACK_PORT)
    owner_ok = any(
        listener["name"].lower() == "cli-proxy-api.exe" or "cli-proxy-api.exe" in listener["command_line"].lower()
        for listener in listeners
    )
    conflicts = [
        listener
        for listener in listeners
        if listener["name"].lower() != "cli-proxy-api.exe" and "cli-proxy-api.exe" not in listener["command_line"].lower()
    ]
    return 200, {
        "ok": True,
        "port": CALLBACK_PORT,
        "owner_ok": owner_ok,
        "listeners": listeners,
        "conflicts": conflicts,
    }


def antigravity_status() -> tuple[int, dict]:
    try:
        req = urllib.request.Request(
            "http://127.0.0.1:9800/v1/models",
            headers={"Authorization": "Bearer agy-local-key", "Accept": "application/json"},
        )
        with urllib.request.urlopen(req, timeout=5) as resp:
            data = json.loads(resp.read())
            models = data.get("data", [])
            return 200, {"ok": True, "status": "online", "models": models, "count": len(models)}
    except Exception as exc:
        return 200, {"ok": False, "status": "offline", "error": str(exc), "models": [], "count": 0}


def start_antigravity_bridge() -> tuple[int, dict]:
    import socket
    # Check if port 9800 is already in use
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        if s.connect_ex(("127.0.0.1", 9800)) == 0:
            return 200, {"ok": True, "already_running": True, "message": "CDP Bridge 已在运行 (端口 9800 已占用)。"}

    bridge_main = ANTIGRAVITY_BRIDGE_DIR / "main.py"
    if not bridge_main.exists():
        return 404, {"ok": False, "error": f"Bridge script not found: {bridge_main}"}

    python_exe = shutil.which("python") or "python"
    subprocess.Popen(
        [python_exe, str(bridge_main)],
        cwd=str(ANTIGRAVITY_BRIDGE_DIR),
        creationflags=subprocess.CREATE_NEW_CONSOLE,
    )
    return 200, {"ok": True, "already_running": False, "message": "Antigravity CDP Bridge 正在启动 (端口 9800)..."}


class LocalPanelHandler(SimpleHTTPRequestHandler):
    extensions_map = {
        **SimpleHTTPRequestHandler.extensions_map,
        ".html": "text/html; charset=utf-8",
        ".js": "application/javascript; charset=utf-8",
        ".css": "text/css; charset=utf-8",
    }

    def send_json(self, status: int, response: dict) -> None:
        body = json.dumps(response).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def parse_json_body(self) -> dict:
        length = int(self.headers.get("Content-Length", "0"))
        raw_body = self.rfile.read(length)
        return json.loads(raw_body.decode("utf-8") or "{}")

    def do_GET(self) -> None:
        if self.path == "/api/callback-port-status":
            status, response = callback_port_status()
            self.send_json(status, response)
            return
        if self.path == "/api/antigravity-status":
            status, response = antigravity_status()
            self.send_json(status, response)
            return
        if self.path.startswith("/api/"):
            self.send_error(404, "Not Found")
            return
        super().do_GET()

    def do_POST(self) -> None:
        try:
            if self.path == "/api/open-url":
                status, response = open_url(self.parse_json_body())
            elif self.path == "/api/start-antigravity-bridge":
                status, response = start_antigravity_bridge()
            else:
                self.send_error(404, "Not Found")
                return
        except json.JSONDecodeError:
            status, response = 400, {"ok": False, "error": "Invalid JSON payload."}
        except Exception as exc:  # pragma: no cover - local helper path
            status, response = 500, {"ok": False, "error": str(exc)}

        self.send_json(status, response)


def main() -> None:
    os.chdir(ROOT)
    cleanup_temp_profiles()
    server = ThreadingHTTPServer((HOST, PORT), LocalPanelHandler)
    print(f"Local panel running at http://{HOST}:{PORT}")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
