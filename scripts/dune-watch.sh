#!/usr/bin/env bash
# =============================================================================
# dune-watch.sh -- watch dune-prod for game-server crashes and downtime and post to Discord.
# =============================================================================
#   dune-watch.sh                run one check (what the timer does); posts only when something changed
#   dune-watch.sh --dry-run      run one check, print the messages instead of posting them
#   dune-watch.sh --selftest     post ONE test message (proves the webhook and the mention work)
#   dune-watch.sh --install-timer [--no-enable]   write and enable a 5-minute systemd timer (run as root)
#
# It only READS prod (one ssh, `dune status` plus the crash journals); it never restarts or changes anything.
# What it posts, each with the mention:
#   RESTART    a game-server container started again (any route: console, command line, Discord, a crash). Maps
#              whose `dune maps` mode is dynamic or overmap-active (Arrakeen, Deep Desert, ...) come online on
#              demand and are not reported; always-on maps, Overmap, Survival_1 and the gateway are.
#   CRASH      a game server's crash journal grew (which partition, when, and how many in the last 24 h)
#   NOT READY  the game has not been READY for BK_WATCH_DOWN_CHECKS checks in a row (default 3 = 15 minutes);
#              repeated every BK_WATCH_REMIND_MIN minutes (default 60) while it lasts
#   RECOVERED  READY again after a NOT READY alert
#   UNREACHABLE  prod could not be reached over ssh for BK_WATCH_DOWN_CHECKS checks in a row
# Escalation (opt-in, severe outages only; the Discord posts above are unchanged): a NOT READY lasting
# BK_WATCH_ESCALATE_MIN minutes (default 30) or an UNREACHABLE is also sent as a Discord DM
# (BK_WATCH_DM_CMD: a command that takes the message on stdin, see tools/dm-operator/) and as an email
# (BK_WATCH_EMAIL_TO, sent with the host's `mail`). It repeats every BK_WATCH_ESCALATE_REPEAT_MIN minutes
# (default 15) until prod is READY / readable again, then sends one RECOVERED message the same way.
# Configuration (backup.env): BK_DISCORD_WEBHOOK_FILE (the webhook, by path), BK_WATCH_MENTION='<@id>' (falls
# back to BK_ALERT_MENTION), BK_WATCH_SSH (default dune@192.168.20.10), BK_WATCH_SSH_OPTS.
# =============================================================================
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=backup-common.sh
. "$here/backup-common.sh"
bk_load_config 2>/dev/null || true
BK_JOB=dune-watch
export BK_JOB

dry=0
mode=check
enable=1
for arg in "$@"; do
  case "$arg" in
    --dry-run) dry=1 ;;
    --selftest) mode=selftest ;;
    --install-timer) mode=install ;;
    --no-enable) enable=0 ;;
    *) echo "usage: $0 [--dry-run | --selftest | --install-timer [--no-enable]]" >&2; exit 2 ;;
  esac
done

mention="${BK_WATCH_MENTION:-${BK_ALERT_MENTION:-}}"
target="${BK_WATCH_SSH:-dune@192.168.20.10}"
down_need="${BK_WATCH_DOWN_CHECKS:-3}"
remind_s=$((${BK_WATCH_REMIND_MIN:-60} * 60))
[[ "$down_need" =~ ^[0-9]+$ ]] && [ "$down_need" -ge 1 ] || { echo "BK_WATCH_DOWN_CHECKS must be a positive number" >&2; exit 2; }
[[ "$remind_s" =~ ^[0-9]+$ ]] || { echo "BK_WATCH_REMIND_MIN must be a number" >&2; exit 2; }

post() {
  if [ "$dry" -eq 1 ]; then printf 'WOULD POST: %s %s\n' "$mention" "$1"; else bk_notify "$mention $1"; fi
}

# Escalation for severe outages: a Discord DM and an email, both optional, neither able to fail the watch.
esc_min="${BK_WATCH_ESCALATE_MIN:-30}"
esc_repeat_s=$((${BK_WATCH_ESCALATE_REPEAT_MIN:-15} * 60))
esc_dm="${BK_WATCH_DM_CMD:-}"
esc_mail="${BK_WATCH_EMAIL_TO:-}"
[[ "$esc_min" =~ ^[0-9]+$ ]] || { echo "BK_WATCH_ESCALATE_MIN must be a number" >&2; exit 2; }
[[ "$esc_repeat_s" =~ ^[0-9]+$ ]] || { echo "BK_WATCH_ESCALATE_REPEAT_MIN must be a number" >&2; exit 2; }
esc_need=$(((esc_min + 4) / 5))
esc_on=0
{ [ "$esc_min" -gt 0 ] && { [ -n "$esc_dm" ] || [ -n "$esc_mail" ]; }; } && esc_on=1

# escalate_send SUBJECT MESSAGE
escalate_send() {
  local msg
  msg="$(printf '%s' "$2" | bk_redact)"
  [ "${#msg}" -le 1900 ] || msg="${msg:0:1890} [truncated]"
  if [ "$dry" -eq 1 ]; then printf 'WOULD ESCALATE (%s): %s\n' "$1" "$msg"; return 0; fi
  if [ -n "$esc_dm" ]; then
    printf '%s\n' "$msg" | timeout 30 bash -c "$esc_dm" >/dev/null 2>&1 || bk_log "escalation: Discord DM failed (ignored)"
  fi
  if [ -n "$esc_mail" ]; then
    printf '%s\n' "$msg" | timeout 30 mail -s "dune-prod: $1" "$esc_mail" >/dev/null 2>&1 || bk_log "escalation: email failed (ignored)"
  fi
  return 0
}

if [ "$mode" = "install" ]; then
  unit_dir="${UNIT_DIR:-/etc/systemd/system}"
  mkdir -p "$unit_dir"
  cat >"$unit_dir/r740-dune-watch.service" <<UNIT
[Unit]
Description=Watch dune-prod for crashes and downtime (Discord alert)
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=$here/dune-watch.sh
TimeoutStartSec=2min
Nice=10
NoNewPrivileges=yes
PrivateTmp=yes
UNIT
  cat >"$unit_dir/r740-dune-watch.timer" <<UNIT
[Unit]
Description=Schedule: watch dune-prod every 5 minutes

[Timer]
OnBootSec=2min
OnUnitActiveSec=5min
AccuracySec=30s

[Install]
WantedBy=timers.target
UNIT
  if [ "$enable" -eq 1 ]; then
    systemctl daemon-reload
    systemctl enable --now r740-dune-watch.timer
  fi
  echo "installed r740-dune-watch units in $unit_dir (enable=$enable)"
  exit 0
fi

if [ "$mode" = "selftest" ]; then
  post "dune-watch test message from $(hostname): the webhook and the mention work. It will post here when a game server crashes or prod is not READY."
  exit 0
fi

bk_lock dune-watch || exit 0
state="$BK_STATE_DIR/dune-watch.state"
declare -A st=()
if [ -r "$state" ]; then
  while IFS='=' read -r k v; do
    [[ "$k" =~ ^[A-Za-z0-9_.-]+$ ]] && st["$k"]="$v"
  done <"$state"
fi
now="$(date +%s)"

# escalate_due KEY: true when KEY was never escalated or the repeat interval has passed; records the time.
escalate_due() {
  local k="esc_$1_at"
  [ "$esc_on" -eq 1 ] || return 1
  if [ "${st[$k]:-0}" -eq 0 ] || [ $((now - st[$k])) -ge "$esc_repeat_s" ]; then st[$k]="$now"; return 0; fi
  return 1
}
# escalate_clear KEY SUBJECT MESSAGE: send the recovery message if KEY was escalated, and reset it.
escalate_clear() {
  local k="esc_$1_at"
  if [ "${st[$k]:-0}" -gt 0 ]; then escalate_send "$2" "$3"; fi
  st[$k]=0
}

# One read-only ssh: game status and every partition's crash journal.
remote='cd ~/dune-awakening-selfhost-docker 2>/dev/null || exit 3
dune status 2>&1 | awk "/^Overall:/ { print \"STATUS \" \$2; exit }"
thr="$(date -u -d "24 hours ago" "+%Y-%m-%d %H:%M:%S")"
docker ps -a --filter "name=^dune-server-" --format "{{.Names}}" 2>/dev/null | while read -r c; do
  echo "CONT $c $(docker inspect --format "{{.State.StartedAt}}" "$c" 2>/dev/null)"
done
dune maps list 2>/dev/null | awk "/Current:/ { print \"MODE \" \$1 \" \" \$3 }"
for f in runtime/game/*/Saved/Crashes/CrashReportsJournal.txt; do
  [ -f "$f" ] || continue
  d="${f#runtime/game/}"; d="${d%%/*}"
  dates="$(grep -o "\"crash_date\":\"[^\"]*\"" "$f" | cut -d\" -f4)"
  n="$(printf "%s\n" "$dates" | grep -c .)"
  l="$(printf "%s\n" "$dates" | tail -1)"
  n24="$(printf "%s\n" "$dates" | awk -v t="$thr" "\$0 >= t" | grep -c .)"
  echo "CRASH $d $n ${n24} ${l// /_}"
done'
# Sietch names (what the console's map navigation shows), looked up per Survival_1 partition.
names_remote=$(cat <<'EOS'
ids="1 $(docker ps -a --filter "name=^dune-server-survival-1-" --format "{{.Names}}" 2>/dev/null | sed -n 's/^dune-server-survival-1-\([0-9][0-9]*\)$/\1/p' | tr '\n' ' ')"
# shellcheck disable=SC2086
dune_dir="$PWD"; python3 "$dune_dir/runtime/scripts/usersettings.py" partition-engine-values-many Survival_1 $ids 2>/dev/null | python3 -c '
import json, re, sys
try:
    d = json.load(sys.stdin)
except Exception:
    sys.exit(0)
for k, v in d.items():
    n = re.sub(r"[^\w .-]", "", str((v or {}).get("server_display_name", ""))).strip()[:40]
    if re.fullmatch(r"[0-9]+", str(k)) and n:
        print("NAME", k, n)
'
EOS
)
remote="$remote"$'\n'"$names_remote"
# shellcheck disable=SC2086  # BK_WATCH_SSH_OPTS is a list of ssh options
out="$(printf '%s\n' "$remote" | ssh ${BK_WATCH_SSH_OPTS:--o BatchMode=yes -o ConnectTimeout=10} "$target" bash -s 2>/dev/null)" || out=""

declare -A sname=()
while read -r tag id nm; do
  [ "$tag" = "NAME" ] && [[ "$id" =~ ^[0-9]+$ && -n "$nm" ]] && sname["$id"]="$nm"
done <<<"$out"
# "survival-1-38" / "dune-server-survival-1" -> "Project Atrium (instance 38)"; anything else unchanged.
label() {
  if [[ "$1" =~ ^(dune-server-)?survival-1(-([0-9]+))?$ ]]; then
    local id="${BASH_REMATCH[3]:-1}"
    [ -n "${sname[$id]:-}" ] && { printf '%s (instance %s)' "${sname[$id]}" "$id"; return; }
  fi
  printf '%s' "$1"
}

msgs=()
if ! printf '%s\n' "$out" | grep -q '^STATUS '; then
  st[ssh_fail]=$(( ${st[ssh_fail]:-0} + 1 ))
  if [ "${st[ssh_fail]}" -eq "$down_need" ]; then
    msgs+=("UNREACHABLE: could not read dune-prod over ssh for ${st[ssh_fail]} checks in a row. The watch cannot see crashes or downtime until this is fixed.")
    st[ssh_alerted]=1
  fi
  if [ "${st[ssh_fail]}" -ge "$down_need" ] && escalate_due unreachable; then
    escalate_send "UNREACHABLE" "UNREACHABLE: the watch could not read dune-prod over ssh for ${st[ssh_fail]} checks in a row (about $((st[ssh_fail] * 5)) minutes). It cannot see crashes or downtime until this is fixed."
  fi
else
  if [ "${st[ssh_alerted]:-0}" = "1" ]; then msgs+=("dune-prod is readable again; the watch is working."); fi
  escalate_clear unreachable "readable again" "RECOVERED: the watch can read dune-prod again."
  st[ssh_fail]=0; st[ssh_alerted]=0

  status="$(printf '%s\n' "$out" | awk '/^STATUS / { print $2; exit }')"
  if [ "$status" = "READY" ]; then
    if [ "${st[down_alerted]:-0}" = "1" ]; then msgs+=("RECOVERED: dune-prod is READY again.") ; fi
    escalate_clear notready "RECOVERED" "RECOVERED: dune-prod is READY again."
    st[down_checks]=0; st[down_alerted]=0
  else
    st[down_checks]=$(( ${st[down_checks]:-0} + 1 ))
    if [ "${st[down_checks]}" -ge "$esc_need" ] && escalate_due notready; then
      escalate_send "NOT READY" "SEVERE: dune-prod has not been READY for ${st[down_checks]} checks in a row (about $((st[down_checks] * 5)) minutes; status $status). Players cannot connect. Check dune status on dune-prod."
    fi
    if [ "${st[down_checks]}" -ge "$down_need" ]; then
      since_alert=$((now - ${st[down_alert_at]:-0}))
      if [ "${st[down_alerted]:-0}" != "1" ]; then
        msgs+=("NOT READY: dune-prod has been $status for ${st[down_checks]} checks in a row (about $((st[down_checks] * 5)) minutes).")
        st[down_alerted]=1; st[down_alert_at]="$now"
      elif [ "$remind_s" -gt 0 ] && [ "$since_alert" -ge "$remind_s" ]; then
        msgs+=("STILL NOT READY: dune-prod is $status after ${st[down_checks]} checks in a row (about $((st[down_checks] * 5)) minutes).")
        st[down_alert_at]="$now"
      fi
    fi
  fi

  crashed=""
  while read -r tag part total n24 last; do
    [ "$tag" = "CRASH" ] || continue
    [[ "$part" =~ ^[A-Za-z0-9_.-]+$ && "$total" =~ ^[0-9]+$ && "$n24" =~ ^[0-9]+$ ]] || continue
    key="crash.${part//./_}"
    if [ -n "${st[$key]:-}" ] && [ "$total" -gt "${st[$key]}" ]; then
      crashed="$crashed
- $(label "$part") crashed (+$((total - st[$key])) new, last at ${last//_/ } UTC); $n24 crash(es) in the last 24 h"
    fi
    st[$key]="$total"
  done <<<"$out"
  if [ -n "$crashed" ]; then msgs+=("CRASH on dune-prod:$crashed"); fi

  # A game-server container whose start time changed was restarted (console, command line, Discord or a crash).
  # On-demand maps (`dune maps` mode dynamic or overmap-active) start whenever a player needs them: not a restart.
  # Crashes are reported by the crash journal above. A container whose map is unknown is reported.
  declare -A mode=()
  while read -r tag map m; do
    [ "$tag" = "MODE" ] || continue
    [[ "$map" =~ ^[A-Za-z0-9_]+$ && "$m" =~ ^[a-z-]+$ ]] || continue
    k="${map,,}"; mode["${k//_/-}"]="$m"
  done <<<"$out"
  restarted=""
  while read -r tag cname started; do
    [ "$tag" = "CONT" ] || continue
    [[ "$cname" =~ ^[A-Za-z0-9_.-]+$ && -n "$started" ]] || continue
    key="cont.${cname//./_}"
    mapkey="${cname#dune-server-}"; mapkey="${mapkey%-[0-9]*}"
    on_demand=0
    case "${mode[$mapkey]:-}" in dynamic|overmap-active) on_demand=1 ;; esac
    if [ -n "${st[$key]:-}" ] && [ "${st[$key]}" != "$started" ] && [ "$on_demand" -eq 0 ]; then
      restarted="$restarted
- $(label "$cname") started again at ${started%%.*} UTC"
    fi
    st[$key]="$started"
  done <<<"$out"
  if [ -n "$restarted" ]; then
    if [ -n "$crashed" ]; then note="(some of these are the crash restarts above)"; else note="(no crash was recorded: a normal restart)"; fi
    msgs+=("RESTART on dune-prod $note:$restarted")
  fi
fi

for m in "${msgs[@]}"; do post "$m"; done

if [ "$dry" -eq 0 ]; then
  tmp="$state.tmp.$$"
  : >"$tmp"
  for k in "${!st[@]}"; do printf '%s=%s\n' "$k" "${st[$k]}" >>"$tmp"; done
  mv "$tmp" "$state"
fi
exit 0
