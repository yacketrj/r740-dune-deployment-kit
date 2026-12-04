#!/usr/bin/env bash
# Forced-command wrapper for the R740's ssh key on the bot VM. It ignores whatever command the client sent,
# reads its settings from ~/.dm-operator.env (DISCORD_BOT_TOKEN_FILE=<path>, DISCORD_DM_USER_ID=<id>) and runs
# dm-operator.py with the message from stdin. Install: see tools/dm-operator/README.md.
set -eu
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
set -a
# shellcheck disable=SC1090,SC1091
. "${DM_OPERATOR_ENV:-$HOME/.dm-operator.env}"
set +a
exec python3 -I "$here/dm-operator.py"
