# dm-operator

Sends the message on stdin as a Discord DM from the bot to one person. `scripts/dune-watch.sh` calls it over ssh to
escalate a severe dune-prod outage (`BK_WATCH_DM_CMD`). It runs on the bot VM because the bot token is there; the
R740 host never holds the token.

## Install on the bot VM (as `bot`)
1. Copy `dm-operator.py` and `dm-operator.sh` to `/home/bot/bin/` (mode 755).
2. Create `/home/bot/.dm-operator.env`, mode 600, with two lines:
   `DISCORD_BOT_TOKEN_FILE=<the path the bot's .env already uses for its token>` and
   `DISCORD_DM_USER_ID=<the numeric Discord user id to message>`.
3. Give the R740 a key limited to this one command, in `/home/bot/.ssh/authorized_keys` (one line):
   `command="/home/bot/bin/dm-operator.sh",restrict ssh-ed25519 <the R740 public key> r740-dune-watch`
4. Test from the R740: `echo test | ssh -o BatchMode=yes bot@192.168.22.10 x` (the `x` is ignored; the forced
   command runs). A DM arrives. You must share a server with the bot and allow DMs from server members.

## Configure the watch (R740 `backup.env`)
```
BK_WATCH_DM_CMD='ssh -o BatchMode=yes -o ConnectTimeout=10 bot@192.168.22.10 dm'
BK_WATCH_EMAIL_TO=<your address>
```
Exit codes: 0 sent, 1 failed, 2 bad configuration. The token is never printed.
