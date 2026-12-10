import os
import sys
import urllib.request
import urllib.error
import json

TOKEN = os.environ.get("BOT_TOKEN", "").strip()
PREFIX = os.environ.get("BOT_PREFIX", "!").strip() or "!"

if not TOKEN:
    print("Missing BOT_TOKEN in server.conf.", file=sys.stderr)
    sys.exit(1)


def get_bot_identity(token: str) -> dict:
    req = urllib.request.Request(
        "https://discord.com/api/v10/users/@me",
        headers={
            "Authorization": f"Bot {token}",
            "User-Agent": "MalinaServerBot (https://github.com, 0.1)",
        },
        method="GET",
    )
    with urllib.request.urlopen(req, timeout=10) as resp:
        return json.loads(resp.read().decode("utf-8"))


def main() -> None:
    try:
        me = get_bot_identity(TOKEN)
        username = me.get("username", "unknown")
        bot_id = me.get("id", "unknown")
        print(f"Discord bot ready: {username} (ID: {bot_id}), prefix: '{PREFIX}'")
    except urllib.error.HTTPError as e:
        print(f"Discord API HTTP error: {e.code} {e.reason}", file=sys.stderr)
        sys.exit(1)
    except Exception as e:
        print(f"Discord connection failed: {e}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
