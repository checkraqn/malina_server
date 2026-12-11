from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import json
import os

BASE_DIR = Path(__file__).resolve().parent
WEBUI_HTML = BASE_DIR / "malina-webui.html"
CONF_PATH = Path("/boot/server.conf")
HOST = "0.0.0.0"
PORT = int(os.environ.get("MALINA_WEBUI_PORT", "80"))


def read_config() -> dict:
    data = {
        "HOSTNAME": "Malina Server v0.1",
        "PROFILE": "ULTIMATE",
        "LANG": "en",
        "THEME": "dark",
        "WEBUI_PORT": str(PORT),
        "AUTO_SYNC": "on",
    }
    if CONF_PATH.exists():
        for line in CONF_PATH.read_text(encoding="utf-8", errors="ignore").splitlines():
            s = line.strip()
            if not s or s.startswith("#") or "=" not in s:
                continue
            k, v = s.split("=", 1)
            data[k.strip()] = v.strip().strip('"').strip("'")
    return data


class MalinaHandler(BaseHTTPRequestHandler):
    def _send_json(self, payload: dict, status: int = 200) -> None:
        raw = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def do_GET(self) -> None:
        path = self.path.split("?", 1)[0]
        if path in ("/", "/index.html", "/malina-webui.html"):
            if not WEBUI_HTML.exists():
                self.send_error(404, "malina-webui.html not found")
                return
            raw = WEBUI_HTML.read_bytes()
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)
            return

        if path == "/api/status":
            self._send_json({"ok": True, "config": read_config()})
            return

        self.send_error(404, "Not found")

    def do_POST(self) -> None:
        path = self.path.split("?", 1)[0]
        length = int(self.headers.get("Content-Length", "0"))
        body = self.rfile.read(length).decode("utf-8", errors="ignore") if length > 0 else "{}"
        try:
            data = json.loads(body) if body.strip() else {}
        except json.JSONDecodeError:
            self._send_json({"ok": False, "error": "invalid json"}, status=400)
            return

        if path == "/api/config":
            cfg = read_config()
            for key in ("HOSTNAME", "PROFILE", "LANG", "THEME", "AUTO_SYNC"):
                if key in data and data[key] is not None:
                    cfg[key] = str(data[key])
            try:
                CONF_PATH.parent.mkdir(parents=True, exist_ok=True)
                lines = [f'{k}="{v}"' for k, v in cfg.items()]
                CONF_PATH.write_text("\n".join(lines) + "\n", encoding="utf-8")
            except OSError as exc:
                self._send_json({"ok": False, "error": str(exc), "config": cfg}, status=200)
                return
            self._send_json({"ok": True, "config": cfg})
            return

        self.send_error(404, "Not found")

    def log_message(self, fmt: str, *args) -> None:
        return


def main() -> None:
    server = ThreadingHTTPServer((HOST, PORT), MalinaHandler)
    print(f"[Malina WebUI] Serving on http://{HOST}:{PORT}")
    server.serve_forever()


if __name__ == "__main__":
    main()
