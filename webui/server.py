import base64
import html
import json
import os
import platform
import shutil
import subprocess
import urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

BOOT_CONF = os.environ.get("BOOT_CONF", "/boot/server.conf")
if not os.path.exists(BOOT_CONF) and os.path.exists("./boot/server.conf"):
    BOOT_CONF = "./boot/server.conf"

LOGO_PATH = os.environ.get("MALINA_LOGO_PATH", "./assets/malina-server-beta.png")
if not os.path.exists(LOGO_PATH) and os.path.exists("../assets/malina-server-beta.png"):
    LOGO_PATH = "../assets/malina-server-beta.png"

HOST = os.environ.get("WEBUI_HOST", "0.0.0.0")
PORT = int(os.environ.get("WEBUI_PORT", "8080"))
AUTH_USER = os.environ.get("WEBUI_USER", "root")
AUTH_PASS = os.environ.get("WEBUI_PASS", "root")

ALLOWED_CMDS = {
    "uptime": ["uptime"],
    "ip": ["ip", "-br", "addr"],
    "df": ["df", "-h", "/"],
    "free": ["free", "-m"],
    "conf": ["cat", BOOT_CONF],
}


def read_conf() -> dict:
    data = {
        "BOT_PLATFORM": "discord",
        "BOT_TOKEN": "",
        "BOT_PREFIX": "!",
        "HDMI_ENABLED": "1",
        "HDMI_MODE": "640x480",
        "I2C_DISPLAY_ENABLED": "1",
        "NET_MODE": "dhcp",
        "NET_IFACE": "wlan0",
        "STATIC_IP": "192.168.1.200",
        "STATIC_NETMASK": "255.255.255.0",
        "STATIC_GATEWAY": "192.168.1.1",
        "STATIC_DNS": "1.1.1.1",
        "DHCP_START": "192.168.50.10",
        "DHCP_END": "192.168.50.100",
        "MINIMAL_LOGS": "1",
        "WEBUI_ENABLED": "1",
        "WEBUI_PORT": str(PORT),
        "WEBUI_USER": AUTH_USER,
        "WEBUI_PASS": AUTH_PASS,
    }
    if os.path.exists(BOOT_CONF):
        with open(BOOT_CONF, "r", encoding="utf-8", errors="replace") as f:
            for line in f:
                s = line.strip()
                if not s or s.startswith("#") or "=" not in s:
                    continue
                k, v = s.split("=", 1)
                data[k.strip()] = v.strip()
    return data


def write_conf(updates: dict) -> None:
    lines = []
    if os.path.exists(BOOT_CONF):
        with open(BOOT_CONF, "r", encoding="utf-8", errors="replace") as f:
            lines = f.read().splitlines()

    seen = set()
    out = []
    for line in lines:
        s = line.strip()
        if s and not s.startswith("#") and "=" in s:
            k, _ = s.split("=", 1)
            key = k.strip()
            if key in updates:
                out.append(f"{key}={updates[key]}")
                seen.add(key)
                continue
        out.append(line)

    for key, val in updates.items():
        if key not in seen:
            out.append(f"{key}={val}")

    parent = os.path.dirname(os.path.abspath(BOOT_CONF))
    if parent:
        os.makedirs(parent, exist_ok=True)
    with open(BOOT_CONF, "w", encoding="utf-8") as f:
        f.write("\n".join(out) + "\n")


def get_metrics() -> dict:
    load1 = "n/a"
    try:
        l1, _, _ = os.getloadavg()
        load1 = f"{l1:.2f}"
    except OSError:
        pass

    mem_total = mem_avail = 0
    if os.path.exists("/proc/meminfo"):
        with open("/proc/meminfo", "r", encoding="utf-8") as f:
            for line in f:
                if line.startswith("MemTotal:"):
                    mem_total = int(line.split()[1]) // 1024
                elif line.startswith("MemAvailable:"):
                    mem_avail = int(line.split()[1]) // 1024

    disk_free = "n/a"
    try:
        st = shutil.disk_usage("/")
        disk_free = f"{st.free // (1024 * 1024)} MB"
    except OSError:
        pass

    temp = "n/a"
    thermal_path = "/sys/class/thermal/thermal_zone0/temp"
    if os.path.exists(thermal_path):
        try:
            with open(thermal_path, "r", encoding="utf-8") as f:
                temp = f"{int(f.read().strip()) / 1000:.1f} C"
        except (ValueError, OSError):
            pass

    warnings = []
    conf = read_conf()
    if not conf.get("BOT_TOKEN"):
        warnings.append("BOT_TOKEN is not set in server.conf")
    if mem_total and mem_avail and mem_avail < 80:
        warnings.append(f"Low available RAM: {mem_avail} MB")

    return {
        "host": platform.node() or "malina-z2w",
        "arch": platform.machine() or "aarch64",
        "load1": load1,
        "ram_mb": f"{mem_avail} / {mem_total} MB" if mem_total else "n/a",
        "disk_free": disk_free,
        "temp": temp,
        "warnings": warnings,
    }


def render_page(msg: str = "", cmd_out: str = "") -> str:
    c = read_conf()
    m = get_metrics()
    warn_html = "".join(f"<li class='warn'>{html.escape(w)}</li>" for w in m["warnings"]) or "<li class='ok'>No warnings</li>"
    msg_html = f"<div class='banner'>{html.escape(msg)}</div>" if msg else ""
    cmd_html = f"<pre class='term'>{html.escape(cmd_out)}</pre>" if cmd_out else ""
    logo_html = (
        '<img src="/assets/malina-server-beta.png" alt="Malina Server Beta" '
        'style="width:48px;height:48px;object-fit:contain;border-radius:8px;background:#fff;padding:2px;">'
        if os.path.exists(LOGO_PATH)
        else ""
    )

    return f"""<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <title>Malina Server Beta — Ultimate Web UI</title>
  <style>
    body {{ font-family: Arial, sans-serif; background: #101318; color: #f1f5f9; margin: 0; padding: 20px; }}
    .grid {{ display: grid; grid-template-columns: repeat(auto-fit, minmax(300px, 1fr)); gap: 16px; max-width: 1100px; margin: auto; }}
    .card {{ background: #181d26; border: 1px solid #283040; border-radius: 10px; padding: 16px; }}
    h1, h2 {{ margin: 0 0 12px 0; font-size: 18px; }}
    h1 {{ font-size: 24px; }}
    .sub {{ color: #94a3b8; font-size: 13px; margin-bottom: 16px; }}
    label {{ display: block; font-size: 12px; color: #cbd5e1; margin-top: 8px; }}
    input, select {{ width: 100%; box-sizing: border-box; padding: 7px 9px; margin-top: 4px; border-radius: 6px; border: 1px solid #334155; background: #0f131a; color: #f8fafc; }}
    button {{ margin-top: 10px; padding: 8px 12px; border: 0; border-radius: 6px; background: #2563eb; color: #fff; cursor: pointer; font-weight: 600; }}
    button.danger {{ background: #dc2626; }}
    button.sec {{ background: #334155; }}
    .term {{ background: #090b10; color: #a7f3d0; padding: 12px; border-radius: 8px; overflow-x: auto; font-family: monospace; font-size: 12px; }}
    .banner {{ background: #1e3a8a; color: #eff6ff; padding: 10px 14px; border-radius: 8px; margin: 0 auto 16px auto; max-width: 1100px; }}
    .warn {{ color: #fbbf24; }}
    .ok {{ color: #4ade80; }}
    ul {{ margin: 6px 0 0 18px; padding: 0; }}
    .hdr {{ display:flex; align-items:center; gap:12px; }}
  </style>
</head>
<body>
  <div style="max-width:1100px;margin:auto;">
    <div class="hdr">
      {logo_html}
      <h1>Malina Server Beta <span style="color:#94a3b8;font-family:monospace;font-size:16px;">ULTIMATE</span></h1>
    </div>
    <div class="sub">Host: {html.escape(m["host"])} ({html.escape(m["arch"])}) | Config: {html.escape(BOOT_CONF)}</div>
  </div>
  {msg_html}
  <div class="grid">
    <div class="card">
      <h2>System Specs & Warnings</h2>
      <div>Load (1m): <b>{html.escape(m["load1"])}</b></div>
      <div>RAM Free/Total: <b>{html.escape(m["ram_mb"])}</b></div>
      <div>Root Free: <b>{html.escape(m["disk_free"])}</b></div>
      <div>CPU Temp: <b>{html.escape(m["temp"])}</b></div>
      <div style="margin-top:10px;"><b>Warnings:</b><ul>{warn_html}</ul></div>
    </div>

    <div class="card">
      <h2>Bot & Power Actions</h2>
      <form method="post" action="/action">
        <input type="hidden" name="act" value="restart_bot">
        <button type="submit">Restart Bot ({html.escape(c["BOT_PLATFORM"])})</button>
      </form>
      <form method="post" action="/action" onsubmit="return confirm('Reboot Raspberry Pi Zero 2 W?');">
        <input type="hidden" name="act" value="reboot">
        <button type="submit" class="danger">Reboot Device</button>
      </form>
    </div>

    <div class="card">
      <h2>Display & HDMI (640x480)</h2>
      <form method="post" action="/save">
        <label>HDMI Enabled (1 / 0)</label>
        <select name="HDMI_ENABLED">
          <option value="1" {"selected" if c["HDMI_ENABLED"] == "1" else ""}>1 (Enabled)</option>
          <option value="0" {"selected" if c["HDMI_ENABLED"] == "0" else ""}>0 (Disabled)</option>
        </select>
        <label>HDMI Mode</label>
        <input type="text" name="HDMI_MODE" value="{html.escape(c["HDMI_MODE"])}">
        <label>I2C Display Enabled (1 / 0)</label>
        <select name="I2C_DISPLAY_ENABLED">
          <option value="1" {"selected" if c["I2C_DISPLAY_ENABLED"] == "1" else ""}>1 (Enabled)</option>
          <option value="0" {"selected" if c["I2C_DISPLAY_ENABLED"] == "0" else ""}>0 (Disabled)</option>
        </select>
        <button type="submit">Save & Apply Display</button>
      </form>
    </div>

    <div class="card">
      <h2>Network & DHCP</h2>
      <form method="post" action="/save">
        <label>Network Mode</label>
        <select name="NET_MODE">
          <option value="dhcp" {"selected" if c["NET_MODE"] == "dhcp" else ""}>dhcp</option>
          <option value="static" {"selected" if c["NET_MODE"] == "static" else ""}>static</option>
          <option value="dhcp-server" {"selected" if c["NET_MODE"] == "dhcp-server" else ""}>dhcp-server</option>
        </select>
        <label>Interface</label>
        <input type="text" name="NET_IFACE" value="{html.escape(c["NET_IFACE"])}">
        <label>Static IP / Server IP</label>
        <input type="text" name="STATIC_IP" value="{html.escape(c["STATIC_IP"])}">
        <label>Netmask / Gateway / DNS</label>
        <input type="text" name="STATIC_NETMASK" value="{html.escape(c["STATIC_NETMASK"])}">
        <input type="text" name="STATIC_GATEWAY" value="{html.escape(c["STATIC_GATEWAY"])}">
        <input type="text" name="STATIC_DNS" value="{html.escape(c["STATIC_DNS"])}">
        <label>DHCP Range (Start - End)</label>
        <input type="text" name="DHCP_START" value="{html.escape(c["DHCP_START"])}">
        <input type="text" name="DHCP_END" value="{html.escape(c["DHCP_END"])}">
        <button type="submit">Save & Apply Network</button>
      </form>
    </div>

    <div class="card">
      <h2>Bot Settings (Discord / Telegram)</h2>
      <form method="post" action="/save">
        <label>Platform</label>
        <select name="BOT_PLATFORM">
          <option value="discord" {"selected" if c["BOT_PLATFORM"] == "discord" else ""}>discord</option>
          <option value="telegram" {"selected" if c["BOT_PLATFORM"] == "telegram" else ""}>telegram</option>
        </select>
        <label>Bot Token</label>
        <input type="text" name="BOT_TOKEN" value="{html.escape(c["BOT_TOKEN"])}">
        <label>Discord Prefix</label>
        <input type="text" name="BOT_PREFIX" value="{html.escape(c["BOT_PREFIX"])}">
        <button type="submit">Save Bot Config</button>
      </form>
    </div>

    <div class="card">
      <h2>Safe Quick Console</h2>
      <form method="post" action="/console">
        <label>Command</label>
        <select name="cmd">
          <option value="uptime">uptime</option>
          <option value="ip">ip -br addr</option>
          <option value="df">df -h /</option>
          <option value="free">free -m</option>
          <option value="conf">cat server.conf</option>
        </select>
        <button type="submit" class="sec">Run Command</button>
      </form>
      {cmd_html}
    </div>
  </div>
</body>
</html>"""


class Handler(BaseHTTPRequestHandler):
    def _authed(self) -> bool:
        hdr = self.headers.get("Authorization", "")
        if not hdr.startswith("Basic "):
            self.send_response(401)
            self.send_header("WWW-Authenticate", 'Basic realm="Malina Server"')
            self.end_headers()
            return False
        try:
            raw = base64.b64decode(hdr.split(" ", 1)[1]).decode("utf-8")
            u, p = raw.split(":", 1)
            if u == AUTH_USER and p == AUTH_PASS:
                return True
        except Exception:
            pass
        self.send_response(401)
        self.send_header("WWW-Authenticate", 'Basic realm="Malina Server"')
        self.end_headers()
        return False

    def _send_html(self, body: str, code: int = 200) -> None:
        encoded = body.encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(encoded)))
        self.end_headers()
        self.wfile.write(encoded)

    def do_GET(self) -> None:
        if not self._authed():
            return
        if self.path.startswith("/assets/malina-server-beta.png") and os.path.exists(LOGO_PATH):
            with open(LOGO_PATH, "rb") as f:
                data = f.read()
            self.send_response(200)
            self.send_header("Content-Type", "image/png")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
            return
        if self.path.startswith("/api/status"):
            payload = json.dumps({"metrics": get_metrics(), "config": read_conf()}, indent=2).encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(payload)))
            self.end_headers()
            self.wfile.write(payload)
            return
        self._send_html(render_page())

    def do_POST(self) -> None:
        if not self._authed():
            return
        length = int(self.headers.get("Content-Length", "0"))
        raw = self.rfile.read(length).decode("utf-8", errors="replace")
        form = {k: v[0] for k, v in urllib.parse.parse_qs(raw).items()}

        if self.path == "/save":
            allowed_keys = [
                "BOT_PLATFORM", "BOT_TOKEN", "BOT_PREFIX",
                "HDMI_ENABLED", "HDMI_MODE", "I2C_DISPLAY_ENABLED",
                "NET_MODE", "NET_IFACE", "STATIC_IP", "STATIC_NETMASK",
                "STATIC_GATEWAY", "STATIC_DNS", "DHCP_START", "DHCP_END",
            ]
            updates = {k: form[k] for k in allowed_keys if k in form}
            write_conf(updates)
            if os.path.exists("./scripts/apply-display.sh"):
                subprocess.run(["sh", "./scripts/apply-display.sh", BOOT_CONF], check=False)
            if os.path.exists("./scripts/apply-network.sh"):
                subprocess.run(["sh", "./scripts/apply-network.sh", BOOT_CONF], check=False)
            self._send_html(render_page("Configuration saved and applied."))
            return

        if self.path == "/action":
            act = form.get("act", "")
            if act == "restart_bot":
                subprocess.run(["pkill", "-f", "bot-runner.sh"], check=False)
                subprocess.run(["pkill", "-f", "discord_bot.py"], check=False)
                subprocess.run(["pkill", "-f", "telegram_bot.py"], check=False)
                if os.path.exists("./scripts/bot-runner.sh"):
                    subprocess.Popen(["sh", "./scripts/bot-runner.sh", BOOT_CONF])
                self._send_html(render_page("Bot restart triggered."))
                return
            if act == "reboot":
                self._send_html(render_page("Reboot command sent."))
                subprocess.Popen(["reboot"])
                return

        if self.path == "/console":
            key = form.get("cmd", "uptime")
            argv = ALLOWED_CMDS.get(key, ["uptime"])
            try:
                res = subprocess.run(argv, capture_output=True, text=True, timeout=5)
                out = (res.stdout or "") + (res.stderr or "")
            except Exception as e:
                out = str(e)
            self._send_html(render_page(f"Executed: {' '.join(argv)}", out.strip() or "(empty)"))
            return

        self._send_html(render_page("Unknown endpoint"), 404)

    def log_message(self, format: str, *args) -> None:
        return


def main() -> None:
    server = ThreadingHTTPServer((HOST, PORT), Handler)
    print(f"Malina Server Web UI listening on http://{HOST}:{PORT} (user={AUTH_USER})")
    server.serve_forever()


if __name__ == "__main__":
    main()
