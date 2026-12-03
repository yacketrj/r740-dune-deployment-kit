#!/usr/bin/env bats
# dmoperator.bats -- tools/dm-operator/dm-operator.py against a local fake Discord API.
load helper

setup() {
  setup_env
  T="$BATS_TEST_TMPDIR"
  PY="$REPO_ROOT/tools/dm-operator/dm-operator.py"
  printf 'TOKEN-VALUE-1234\n' >"$T/tok"; chmod 600 "$T/tok"
  cat >"$T/srv.py" <<'PYEOF'
import http.server, json, sys, os
log = os.environ["LOG"]
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_POST(self):
        body = self.rfile.read(int(self.headers.get("Content-Length", 0))).decode()
        open(log, "a").write(json.dumps({"path": self.path, "auth": self.headers.get("Authorization"), "body": body}) + "\n")
        if os.environ.get("FAIL") == "1":
            self.send_response(403); self.end_headers(); self.wfile.write(b"{}"); return
        self.send_response(200); self.send_header("Content-Type", "application/json"); self.end_headers()
        self.wfile.write(b'{"id":"999"}')
s = http.server.HTTPServer(("127.0.0.1", 0), H)
open(sys.argv[1], "w").write(str(s.server_port))
s.serve_forever()
PYEOF
}
start_server() {
  LOG="$T/req.log" FAIL="${1:-0}" python3 -I "$T/srv.py" "$T/port" &
  SRV=$!
  local i; for i in $(seq 1 50); do [ -s "$T/port" ] && break; sleep 0.1; done
  export DISCORD_API_BASE="http://127.0.0.1:$(cat "$T/port")" DISCORD_BOT_TOKEN_FILE="$T/tok" DISCORD_DM_USER_ID=123456789012345678
}
teardown() { [ -n "${SRV:-}" ] && kill "$SRV" 2>/dev/null || true; }

@test "opens a DM channel to the user, then posts the message there" {
  start_server
  run bash -c 'printf "prod is down\n" | python3 -I "$0"' "$PY"
  [ "$status" -eq 0 ]
  [ "$(wc -l <"$T/req.log")" = "2" ]
  sed -n 1p "$T/req.log" | grep -q '"path": "/users/@me/channels"'
  sed -n 1p "$T/req.log" | grep -q '123456789012345678'
  sed -n 2p "$T/req.log" | grep -q '"path": "/channels/999/messages"'
  sed -n 2p "$T/req.log" | grep -q 'prod is down'
  sed -n 2p "$T/req.log" | grep -q 'Bot TOKEN-VALUE-1234'
}

@test "a Discord error exits 1 and never prints the token" {
  start_server 1
  run bash -c 'printf "x\n" | python3 -I "$0" 2>&1' "$PY"
  [ "$status" -eq 1 ]
  [[ "$output" == *"HTTP 403"* ]]
  [[ "$output" != *TOKEN-VALUE* ]]
}

@test "missing or malformed configuration exits 2 and sends nothing" {
  start_server
  DISCORD_DM_USER_ID=not-a-number run bash -c 'printf "x\n" | python3 -I "$0"' "$PY"
  [ "$status" -eq 2 ]
  DISCORD_BOT_TOKEN_FILE="$T/missing" run bash -c 'printf "x\n" | python3 -I "$0"' "$PY"
  [ "$status" -eq 2 ]
  run bash -c ': | python3 -I "$0"' "$PY"
  [ "$status" -eq 2 ]
  [ ! -s "$T/req.log" ]
}
