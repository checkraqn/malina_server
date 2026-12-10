import os
import sys
import urllib.request
import urllib.error
import json

TOKEN = os.environ.get("BOT_TOKEN", "").strip()

if not TOKEN:
    print("Missing BOT_TOKEN in server.conf.", file=sys.stderr)
    sys.exit(1)


def get_bot_identity(token: str) -> dict:
    url = f"https://api.telegram.org/bot{token}/getMe"
    req = urllib.request.Request(url, method="GET")
    with urllib.request.urlopen(req, timeout=10) as resp:
        return json.loads(resp.read().decode("utf-8"))


def main() -> None:
    try:
        data = get_bot_identity(TOKEN)
        if not data.get("ok"):
            print("Telegram API returned ok=false", file=sys.stderr)
            sys.exit(1)
        me = data.get("result", {})
        username = me.get("username", "unknown")
        bot_id = me.get("id", "unknown")
        print(f"Telegram bot ready: @{username} (ID: {bot_id})")
    except urllib.error.HTTPError as e:
        print(f"Telegram API HTTP error: {e.code} {e.reason}", file=sys.stderr)
        sys.exit(1)
    except Exception as e:
        print(f"Telegram connection failed: {e}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
