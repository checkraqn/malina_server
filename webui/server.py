from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import json
import os

BASE_DIR = Path(__file__).resolve().parent
HTML_FILE = BASE_DIR / "malina-webui.html"
CONF_FILE = Path("/boot/server.conf")
HOST = "0.0.0.0"
PORT = int(os.environ.get("MALINA_WEBUI_PORT", "80"))


def load_conf() -> dict:
    cfg = {
        "HOSTNAME": "Malina Server v0.1",
        "PROFILE": "ULTIMATE",
        "LANG": "en",
        "THEME": "dark",
        "WEBUI_PORT": str(PORT),
        "AUTO_SYNC": "on",
    }
    if CONF_FILE.exists():
        for line in CONF_FILE.read_text(encoding="utf-8", errors="ignore").splitlines():
            s = line.strip()
            if not s or s.startswith("#") or "=" not in s:
                continue
            k, v = s.split("=", 1)
            cfg[k.strip()] = v.strip().strip('"').strip("'")
    return cfg


class Handler(BaseHTTPRequestHandler):
    def _json(self, data: dict, code: int = 200) -> None:
        raw = json.dumps(data, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def do_GET(self) -> None:
        route = self.path.split("?", 1)[0]
        if route in ("/", "/index.html", "/malina-webui.html"):
            if not HTML_FILE.exists():
                self.send_error(404, "malina-webui.html not found")
                return
            raw = HTML_FILE.read_bytes()
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)
            return
        if route == "/api/status":
            self._json({"ok": True, "config": load_conf()})
            return
        self.send_error(404, "Not found")

    def do_POST(self) -> None:
        route = self.path.split("?", 1)[0]
        length = int(self.headers.get("Content-Length", "0"))
        raw = self.rfile.read(length).decode("utf-8", errors="ignore") if length > 0 else "{}"
        try:
            payload = json.loads(raw) if raw.strip() else {}
        except json.JSONDecodeError:
            self._json({"ok": False, "error": "invalid json"}, code=400)
            return

        if route == "/api/config":
            cfg = load_conf()
            for key in ("HOSTNAME", "PROFILE", "LANG", "THEME", "AUTO_SYNC"):
                if key in payload and payload[key] is not None:
                    cfg[key] = str(payload[key])
            try:
                CONF_FILE.parent.mkdir(parents=True, exist_ok=True)
                lines = [f'{k}="{v}"' for k, v in cfg.items()]
                CONF_FILE.write_text("\n".join(lines) + "\n", encoding="utf-8")
            except OSError as exc:
                self._json({"ok": False, "error": str(exc), "config": cfg}, code=200)
                return
            self._json({"ok": True, "config": cfg})
            return
        self.send_error(404, "Not found")

    def log_message(self, fmt: str, *args) -> None:
        return


def main() -> None:
    srv = ThreadingHTTPServer((HOST, PORT), Handler)
    print(f"[Malina WebUI] http://{HOST}:{PORT}")
    srv.serve_forever()


if __name__ == "__main__":
    main()
