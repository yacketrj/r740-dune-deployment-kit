#!/usr/bin/env python3
"""Send the message on stdin as a Discord direct message to one user, as the bot.

Runs where the bot token lives (the bot VM); the R740 host never sees the token.
  DISCORD_BOT_TOKEN_FILE  path of a file holding the bot token (required)
  DISCORD_DM_USER_ID      numeric Discord user id to message (required)
  DISCORD_API_BASE        override for tests (default https://discord.com/api/v10)
Exit 0 sent, 1 failed, 2 bad configuration. The token is never printed or logged.
"""
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request

BASE = os.environ.get("DISCORD_API_BASE", "https://discord.com/api/v10").rstrip("/")
UA = "DiscordBot (https://github.com/yacketrj/r740-dune-deployment-kit, 1)"


def api(token, path, body):
    req = urllib.request.Request(
        BASE + path,
        data=json.dumps(body).encode(),
        headers={"Authorization": "Bot " + token, "Content-Type": "application/json", "User-Agent": UA},
        method="POST",
    )
    for attempt in (1, 2):
        try:
            with urllib.request.urlopen(req, timeout=15) as r:
                return json.load(r)
        except urllib.error.HTTPError as e:
            if e.code == 429 and attempt == 1:
                try:
                    wait = float(json.load(e).get("retry_after", 1))
                except Exception:
                    wait = 1.0
                time.sleep(min(wait, 10))
                continue
            raise


def main():
    token_file = os.environ.get("DISCORD_BOT_TOKEN_FILE", "")
    user = os.environ.get("DISCORD_DM_USER_ID", "")
    if not token_file or not re.fullmatch(r"[0-9]{5,25}", user):
        print("dm-operator: set DISCORD_BOT_TOKEN_FILE and a numeric DISCORD_DM_USER_ID", file=sys.stderr)
        return 2
    try:
        token = open(token_file).read().strip()
    except OSError as e:
        print("dm-operator: cannot read the token file: %s" % e.strerror, file=sys.stderr)
        return 2
    msg = sys.stdin.read().strip()
    if not msg:
        print("dm-operator: empty message", file=sys.stderr)
        return 2
    msg = msg[:1990]
    try:
        ch = api(token, "/users/@me/channels", {"recipient_id": user})
        api(token, "/channels/%s/messages" % ch["id"], {"content": msg})
    except urllib.error.HTTPError as e:
        print("dm-operator: Discord answered HTTP %d" % e.code, file=sys.stderr)
        return 1
    except Exception as e:  # network, bad JSON, missing id
        print("dm-operator: failed (%s)" % type(e).__name__, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
