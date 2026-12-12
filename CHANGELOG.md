# Changelog

This repo has no independent version/release train yet (see the "Internal
tooling" category in this account's Unified Release Configuration docs —
not yet tagged, starts at `v0.1.0` on first real tagged release). Until
then, entries here are grouped by date and reference the merged PR that
introduced them, in Keep a Changelog style, newest first.

## Unreleased

### Added
- **Monthly unattended DB restore drill and a Discord PASS line (#168).** `backup-install-timers.sh` writes `r740-backup-drilldb.{service,timer}` (10th of the month, 03:30, runs `backup-drill.sh db --identity <file>`) only when `BK_DRILL_IDENTITY_FILE` is set; unset, nothing changes. Every drill PASS (pipeline, db, vm) now posts one short line through the existing `bk_notify` webhook (`BK_DRILL_NOTIFY_PASS=0` turns it off); a FAIL still raises the P1 alert. The unattended drill needs the private key readable on the host, which departs from the "host holds only the public key" design; the operator accepted this on 2026-12-11. Docs reviewed: the timer list in the installer header; the runbook does not list the timers and needs no change.
- **`dune-watch` escalates severe outages by Discord DM and email (#164).** A NOT READY lasting 30 minutes (`BK_WATCH_ESCALATE_MIN`), or prod unreachable, now also goes to a Discord DM (`BK_WATCH_DM_CMD`, which calls the new `tools/dm-operator/` on the bot VM so the bot token never reaches the R740 host) and an email (`BK_WATCH_EMAIL_TO`, via the host's `mail`). It repeats every 15 minutes until recovery, then sends one RECOVERED message. Off unless configured; the #bot-logs posts are unchanged. Why: on 2026-12-03 an interrupted game auto-update left prod down for about 5 hours and the channel post went unseen.
### Fixed
- **Dashboards and the partition alert show the Sietch names players see.** They showed the game database's old partition labels, which do not change when a Sietch is renamed. The metrics exporter now reads each instance's display name from the console (read-only, same key, once a minute) and publishes `dune_partition_info`; the Wall, the Game dashboard and the "partition not ready" alert use it, falling back to the database label. Existing series are unchanged, and history shows the current name. Docs reviewed: `09-observability.md` updated.
- **Weekly backup announcements: the audit counts every notice, and a partly failed run says so.** The 30-minute "continues" notices are sent from a background subshell, so the audit never counted them and reported a false `MISMATCH` on any run over 30 minutes (2026-11-24: 6 counted, 9 published). When every guest was attempted and only some failed, players now see "The Record Is Incomplete" instead of "The Recording Was Halted"; a run stopped early, or one where no guest succeeded, still says "halted".

### Changed
- **CT 104 (The Parlor) is retired from the backups.** It was imaged once more on 2026-11-24 (`ct104-20261124-161028`, verified), then destroyed at the operator's request. `BK_VMIDS` in `backup.env.example` and the status script's default list now name 101, 102 and 103; the runbook's weekly-image and drill lists match, and its container-restore example is generic. Existing `ct104-*` images stay on the share until you delete them. The 2026-11-24 weekly run had also failed on 104 with a transient snapshot error; a re-run succeeded.

### Added
- **The Wall and event markers (`Project-Arrakis/meta`#99).** New `dune-wall` dashboard for a TV or phone: a STEADY/WATCH/TROUBLE verdict, the always-on maps as tiles, tick rate per map, arc gauges for pressure, a ready/down lane per map, a tick-rate history in 10 minute cells (idle maps show grey, not red), time-since clocks for the maps and both backups, and the 60 guest vCPUs as a grid. Every dashboard also gets orange (map restart), blue (backup) and red (dune-prod reboot) markers from existing metrics. Docs reviewed: `09-observability.md` updated ("The Wall"). Dashboards only; nothing collected is new and nothing on the game side changed.
- **Internet link monitoring from the UniFi gateway.** New `prometheus-unifi-exporter` (read-only, one endpoint, systemd credential + DynamicUser, 8 tests) feeds the gateway's internet-port counters, latency and last speed test into Prometheus. Shown as an Internet row on the host dashboard, six tiles on the Overview, and an `Internet` field on the status message (share of the 2 Gbit/s plan; falls back to the VM network if the data is missing).
- **Network in Mbit/s, and link-use panels.** The status message shows the game server VM's network as one field in one unit (`↓ 0.00 · ↑ 0.03 Mbit/s`) instead of two fields that switched between kbit/s and Mbit/s. The host dashboard gains a "Network traffic" row: the host card's use as a share of its 1 Gbit/s speed, and traffic sent by each VM. The 7-day peak was about 36 Mbit/s, under 4% of the card. Also removes a compiled `__pycache__` file that had been committed, and ignores such files.
- **Weekly backup announcements are retried and audited.** A failed in-game announcement is retried (every 30 s, up to 8 minutes for a lead warning, 2 for the others) and the log names the reason; after the closing message the job compares what it sent with the console's own command history and logs one `announce audit:` line (OK or MISMATCH). Found on 2026-11-17: the first warning of the weekly run fired during the daily 05:00 restart and failed with no retry and no reason. The announce tests were extended (20 pass; three deliberate breakages are caught).
- **Status message and alerts now post through the Mentat bot (`Project-Arrakis/meta`#99, mentat#469).** `status_post.py` gains a relay mode (`RELAY_URL`) that pushes structured status to the bot, and Alertmanager sends to the bot's alert relay with a bearer token from a file; both post as Sahir Venn · Mentat in the Mentat voice with a random signed quote. The webhook mode and the Discord receiver stay as one-setting rollbacks. Verified live with a test alert end to end.
- **Monitoring pinned to CPUs 40-59 (`Project-Arrakis/meta`#99).** All monitoring containers (Prometheus, Grafana, Alertmanager, the exporters, the status poster, the API and log adapters) now have `cpuset: "40-59"`, away from the map servers' CPUs 0-39; applied live with `docker update` (no restart) and written into the compose files. Postgres, RabbitMQ and the game are unchanged.
- **Dune look for every dashboard, and an Overview home page (`Project-Arrakis/meta`#99).** New `dune-overview` dashboard; banner, section rows and cross-links on all five; state tiles show words with theme status colours; every chart series uses the validated palette by name; shorter tile titles and sensible empty-chart axes. Colours from the MIT Awakening design tokens; heading font Dune Rise (SIL OFL 1.1) vendored unmodified with its licence in `observability/tools/fonts/`. Dashboard titles now read `Arrakis · ...`; UIDs are unchanged, so the public dashboard link still works.
- **"Dune - Database and queues" dashboard (`Project-Arrakis/meta`#99).** Private, 21 panels from Core's existing Postgres and RabbitMQ exporters (no new collection): connections and limit, connections by state, transactions, cache hit ratio, rows changed, database size, rollback share, and per broker backlog, unacked, connections, publish/deliver rates, unroutable drops, memory and consumers. Every panel was checked through Grafana's own query API before release. The generator now gives each query in a panel a unique refId (duplicates made multi-query panels show no data).
- **Network and disk panels on `dune-host` (`Project-Arrakis/meta`#99).** Seven panels (24 total): NIC errors and drops, TCP retransmits, disk busy, disk latency, disk I/O pressure, Proxmox storage used (thin pool and root) and swap activity, guest and host side by side. Every query was checked against live Prometheus before deploying; `dune-game`'s Server state tile now uses `max(dune_server_ready)` so it shows one value instead of one per past state.
- **Alerts moved to their own Discord channel; tick rate on the private game dashboard (`Project-Arrakis/meta`#99).** Alertmanager now reads `alertmanager/discord-webhook-bot.url` so firing and resolved posts no longer bury the status message, which keeps `discord-webhook.url`. `dune-game` gained the two tick-rate panels (14 panels).
- **Server tick rate per map from the game's own log (`Project-Arrakis/meta`#99).** `obs-game-log` derives ticks per second from the frame counter in each Unreal log line prefix (target 20 Hz; measured median 20.0, p1 17.4), exports counters, and Prometheus records `dune:game_tick_rate:hz` with a low-tick alert (below 18 Hz for 2 minutes). New tick-rate panels on the bursts dashboard and a "Server tick" line in the Discord status message. Docs reviewed: `09-observability.md` updated (method, limits, undo). Operator notes: read-only mount of `runtime/game`; no line contents are stored; the bursts dashboard is public and now includes tick rate per map.
- **Player-facing status message in Discord (`Project-Arrakis/meta`#99).** `obs-status-post` edits one webhook message every 5 minutes with status, players, maps online, a game-performance rating and recent lag spikes, CPU, memory, disk, network and uptime, read from Prometheus. Player-safe by design (no addresses, host names, temperatures or player names). Docs reviewed: `09-observability.md` updated. Operator note: the message is public to everyone who can see the channel; thresholds are in `status_post.py`.
- **Alerting to Discord (`Project-Arrakis/meta`#99).** Twelve alert rules (`dune-alerts.yml`) plus an `obs-alertmanager` container that posts to one Discord channel through a webhook read from a mode-600 file. Connecting Alertmanager also routes Core's existing rules, so anything already firing is sent at once; the known cAdvisor false positive (`DuneContainerMissing`) is silenced. Docs reviewed: `09-observability.md` updated (setup, undo, the channel and webhook-handling warnings). Operator notes: choose the channel before enabling; the webhook URL is a credential.
- **Console API adapter and a game-state dashboard (`Project-Arrakis/meta`#99).** `obs-dune-api` polls four read-only endpoints of the console's HTTP API with a dedicated read-scoped key and serves Prometheus metrics (players online, capacity, server and partition readiness, per-map memory and swap, FLS checks). Job `dune-api` at 10 s; new private dashboard "Dune - Game state and players" with a bursts-versus-players overlay. Docs reviewed: `09-observability.md` updated (install, undo, series, the dormant-partitions caveat). Operator notes: create the key in the console first and keep it in a mode-600 file outside any repo; population is kept off the public bursts dashboard.
- **Board temperatures, fans and power from in-band IPMI (`Project-Arrakis/meta`#99).** `prometheus-ipmi-exporter` on the Proxmox host reads the board's sensors through `/dev/ipmi0` (no iDRAC credentials), scraped by the host agent as job `host-ipmi` every 15 s and shown as three new panels on the host dashboard (CPU/inlet/exhaust temperatures, six fan speeds, server watts). The exporter runs as root with a confinement drop-in because the device is root-only, and listens on localhost only. Docs reviewed: `09-observability.md` updated (install, undo, what is and is not collected). Operator note: one extra Debian package on the Proxmox host; per-DIMM and per-PSU readings still need the iDRAC.
- **Observability: Grafana, burst tracking and host metrics (`Project-Arrakis/meta`#99).** New `docs/09-observability.md` and `observability/`: a Grafana that survives Core stack updates (Core's metrics compose no longer defines one), Prometheus overrides (30 d / 8 GB retention, 5 s scrapes, remote-write receiver), `process-exporter` for per-map main-thread CPU, burst recording rules, two provisioned dashboards with a generator, and a host agent (node-exporter plus Prometheus in agent mode) that pushes host clocks, temperatures and NUMA counters to the prod VM through a one-path, one-source nginx proxy, since the Prod VLAN cannot reach the management LAN. Per-VM CPU and memory come from `prometheus-pve-exporter` (pinned PyPI release in its own venv, read-only `PVEAuditor` token, localhost only). Documents the cAdvisor limitation on Docker 29 (no per-container data). Docs reviewed: `07-live-tuning-2026-11.md` updated (dune-dev now on `vga: std`); no other doc describes metrics. Operator notes: use `observability/prod/metrics-up.sh`, not `dune metrics restart`, which reverts retention; the host setup adds two Debian packages on the Proxmox host.
- **Live tuning record and persistent game-container CPU pin** (`Project-Arrakis/meta`#99, rubberbanding investigation 2026-11-19/20). New `docs/07-live-tuning-2026-11.md` (live sizing, BIOS profile change to `PerfOptimized`, QXL display removal, what was left unchanged); `scripts/guest/dune-game-pin.sh` and `dune-game-pin.service` re-pin `dune-server-*` containers to NUMA node 0 CPUs on every start.
- **Freeze guardrails for VM images (#126).** The guest agent now runs in VMs 101-103, so vzdump freezes each guest's filesystem when it takes the snapshot. New `scripts/backup-freeze-watch.sh` runs next to every VM image in `backup-weekly.sh`: it logs each freeze, warns after `BK_FREEZE_WARN_S` (10 s), forces a thaw and alerts after `BK_FREEZE_MAX_S` (30 s), alerts and tries one thaw when the agent stops answering, and thaws a guest left frozen when the job ends (`BK_FREEZE_WATCH=0` disables it). New opt-in `BK_WEEKLY_MAX_PLAYERS=N` skips the prod VM image while more than N players are online (an unreadable count also skips it). Runbook section "Filesystem freeze guardrails" documents both and the per-guest kill switch `freeze-fs-on-backup=0`. Docs reviewed: runbook and `backup.env.example` updated. Behaviour change for operators: none unless the new settings are used; the watcher is on by default. Live scripts are read from the `backup-live` worktree, which must be updated to pick this up.

### Fixed
- **BIOS and sizing docs corrected to the live host (2026-11-20).** `01-proxmox-install.md` now names the real `SysProfile` value and records that the live host had been on `PerfPerWattOptimizedDapc` with C-states on; `00-START-HERE.md` and `02-provision-vms.sh` carry a correction that the original 152 GB / 40 vCPU sizing is superseded (live: 192 GB / 60 vCPU across both NUMA nodes).
- **Weekly backup guard: an FLS-only WARMING game no longer blocks the run.** `dune status` reports `Overall: WARMING` when Funcom's FLS declarations wait, even with every map READY; on 2026-11-14/15 Funcom's API returned HTTP 500 and the guard refused a forced weekly for an hour (nothing imaged, images 12 days old). `backup-guard.sh` now reads the full status and accepts WARMING only when there is at least one map row, every map row is READY and the gateway DB monitor is OK; a map warming, ISSUE, STOPPED, or a status without a map table is still refused. Two new tests. Docs reviewed: runbook guard paragraph updated. Operator note: the live scripts are read from the `backup-live` worktree, which must be updated to pick this up.
- **Weekly backup: the guard pre-check now waits for a warming game instead of cancelling the run.** `backup-weekly.sh` checked once at about 05:31 and failed on any problem (on 2026-10-20 and 2026-11-10 the game was not READY), skipping the whole week. It now re-checks every `BK_GUARD_PRECHECK_RETRY_S` (default 300) for up to `BK_GUARD_PRECHECK_WAIT_S` (default 3600, never past the hard stop; 0 restores the single check) and only then fails with the same alert. Two new tests (becomes READY after two checks; never READY). Docs reviewed: runbook guard section updated. Operator notes: the live host also sets `BK_WEEKLY_HARD_STOP=08:30` in `backup.env` (default 07:30) so a late start can finish; the live scripts are read from the `backup-live` worktree, which must be updated to pick this up.
- **Flaky test: "db: a damaged archive fails decryption".** It overwrote one byte of the (random) ciphertext with a fixed `0xff`, which left the file unchanged about 1 time in 256, so the archive still decrypted and the push-to-main run for #146 failed (run 37509433631) although the PR run passed. The test now changes the byte to a different value and asserts it changed. Test-only; no script behaviour changes. Docs reviewed: none describe this test.

### Changed
- **dune-watch names the sietch.** Restart and crash alerts now read "Project Atrium (instance 38)" or "Sietch Kadir (instance 1)" instead of `dune-server-survival-1-38`, using the same per-partition display names the console map navigation shows (read-only, in the existing single ssh). If the lookup fails the raw container name is shown as before. Docs reviewed: runbook does not quote alert text, no change needed.

### Changed
- **The USB-copy warning is opt-in (default off).** A verified copy on the desktop share counts as the off-host copy (operator decision, 2026-10-06); moving it to USB is the operator's own routine. `BK_USB_MAX_AGE_D=N` turns the warning on; `backup-usb-done.sh` stays available to record a copy.

### Changed
- **The weekly images move from Sunday 01:00 to Tuesday 05:00** (interim, until the 04:00 Tuesday maintenance window is built). The 30-minute in-game warnings run 05:00-05:30, imaging starts at 05:30 after the game's own 05:00 restart and the 04:30 database dump (the slot of the first prod image on 2026-10-01), window 05:00-07:30 (`BK_WEEKLY_WINDOW_START` / `BK_WEEKLY_HARD_STOP` defaults). The daily at 05:15 finishes during the warning countdown, so they do not overlap. Run `backup-install-timers.sh --no-enable --no-dbtier` again to rewrite the weekly unit.

### Added
- **Off-premises USB copy is now tracked, and alert wording is unambiguous.** New `backup-usb-done.sh [NOTE]` records (evidence log + hash-chained audit log) that you copied the share to the USB key; the hourly alarm warns when the last recorded copy is older than `BK_USB_MAX_AGE_D` days (default 14, `0` = off; never recorded starts a clock at the first check, no instant alarm). Alerts for a failed copy to the desktop now say "DESKTOP COPY FAILED" (the desktop is off this host but in the same building); "off-premises" means only the USB key. Runbook 9b updated.
- **Desktop asleep: keep the local copy and announce the failed off-site save.** The daily/db tier no longer gives up when the SMB share is unreachable: it still pulls, verifies and encrypts, keeps a bit-exact copy in `BK_LOCAL_KEEP_DIR` (default `/var/lib/r740-backup/local-keep`, newest `BK_LOCAL_KEEP_COUNT`=7; empty disables it), posts "OFF-SITE SAVE TO THE DESKTOP FAILED ... kept on this host at ..." to Discord, records `run_degraded`, never records success, and uploads the kept copies to the share on the next run that can reach it. OneDrive is still served. The weekly images are too large to keep locally, so a missing share now fails with an explicit "OFF-SITE SAVE FAILED ... none is kept locally" alert and the previous images are untouched. **Behaviour change:** with no OneDrive remote and an unmounted share the daily run now pulls from prod and keeps the archive locally instead of failing before the pull (set `BK_LOCAL_KEEP_DIR=` for the old behaviour).
- **`dune-watch.sh`: crash and downtime watch for dune-prod.** One read-only ssh every 5 minutes (`--install-timer`) posts to Discord with a mention when a game-server container restarts by any route, when a game server's crash journal grows (partition, time, crashes in 24 h), when the game is not READY for 15 minutes (with reminders and a RECOVERED notice), or when prod cannot be read. `--dry-run` and `--selftest` included. Prompted by partition 38 crashing about hourly with SIGFPE.
- **Restore drill: boot-only check for MAC-matched guests.** The 2026-10-02 prod drills failed at boot with 0 packets because prod's netplan matches its MAC and the restore assigns a new one; `BK_DRILL_KEEP_MAC=1` keeps the live guest's MAC on the isolated scratch NIC. The boot wait now logs progress every minute and tries to save a console screenshot on failure.
- **Restore drill: operator-stop notice and WARMING grace.** Ctrl-C/TERM/HUP now print "INTERRUPTED ... a controlled shutdown, NOT a failure", progress lines and "shutdown complete", are recorded as `drill_interrupted` (not a failed drill) and raise no alert; a guard stop prints its own protective-stop line. The drill guard tolerates the game being WARMING for up to 5 minutes in a row (`BK_DRILL_GUARD_WARMING_GRACE_S`, watcher only; `BK_GUARD_WARMING_GRACE_S` in the guard, default 0); every other state and host check still stops it. A test no longer risks killing a live drill's guard, and test stubs refuse to be written outside the bats sandbox.
- **Guardrails for the VM restore drill** (`backup-drill.sh vm`): so a restore of a production image cannot hurt the host or dune-prod. The drill now refuses to run inside or into the 04:20-05:20 blackout, while a backup runs, or without enough host/NUMA memory; runs the safety guard for the whole run (pre-check plus watcher; refuses if the guard cannot start); caps the restore (`--bwlimit`, a cgroup scope with `MemoryHigh`, a time limit) and lowers the kernel's dirty-page limits for its duration; binds the scratch guest's memory to one NUMA node, confines its CPUs, gives it the lowest CPU weight and limits its disk speed, verifying every value in the config before boot; refuses or strips host-executing and host-sharing config (hookscript, args, hugepages, cicustom, virtiofs, raw devices, other guests' disks; for containers bind mounts and raw lxc settings); destroys the scratch guest interrupt-proof, removes orphan volumes and proves it is gone (a leftover is a P1 and a non-zero exit); records its settings in the audit and evidence logs. `--dry-run` now runs the preflight. **Behaviour change:** the scratch VM is no longer un-pinned: it keeps a NUMA binding (node 1) and CPU affinity (dune-dev's threads). New settings are in `backup.env.example`; the runbook has "How the VM restore drill protects the host and dune-prod".
- **Guard:** memory-pressure check (`BK_GUARD_MEM_PRESSURE_MAX`), thin-pool metadata check (`BK_GUARD_META_MAX`), selectable I/O metric (`BK_GUARD_IO_METRIC` some|full), and a sampler that cannot read (PSI file, `lvs`) is now a reported problem instead of a silent pass. The pressure-directory override is honoured under the test suite only.
- **Safety guard and in-game announcements for unattended weekly images** (`backup-guard.sh`, `backup-announce.sh`, `backup-weekly.sh --guard --announce`): pre-check and live sampling (game READY, disk pressure, thin pool; 3 bad samples stop the job), warnings 30/15/5/1 minutes before the start, a notice at the start and every 30 minutes, and a closing notice, sent through a console API key limited to `admin:broadcast`. Runbook section "Protecting live players" and `backup.env.example` settings documented.

### Changed
- **The weekly images move from Sunday 01:00 to Tuesday 05:00** (interim, until the 04:00 Tuesday maintenance window is built). The 30-minute in-game warnings run 05:00-05:30, imaging starts at 05:30 after the game's own 05:00 restart and the 04:30 database dump (the slot of the first prod image on 2026-10-01), window 05:00-07:30 (`BK_WEEKLY_WINDOW_START` / `BK_WEEKLY_HARD_STOP` defaults). The daily at 05:15 finishes during the warning countdown, so they do not overlap. Run `backup-install-timers.sh --no-enable --no-dbtier` again to rewrite the weekly unit.

### Added

- **Tiered, encrypted backup system** (design v2, issue #119): DB tier
  every 6h, daily set, weekly VM/CT images; age-encrypted (host holds
  the public key only), OneDrive (rclone crypt) plus desktop SMB;
  restricted pull gate on dune-prod, artifact-based alarm with external
  dead-man's-switch, restore drills, readiness doctor, systemd timers,
  sandboxed test runner and a `backup-tests` CI job. Runbook:
  `docs/08-backup-runbook.md`. **Not deployed until the runbook's
  rollout gates pass; the host has no off-box backup until then.**

### Fixed

- **Guest bootstrap now installs and enables `qemu-guest-agent`**: the VMs were
  provisioned with `--agent enabled=1` but the package was never installed, so every weekly
  backup warned "guest agent not running" and images were crash-consistent. Fixed live on
  VMs 101/102/103 on 2026-10-13; this keeps rebuilt VMs from regressing. Refs #126.

- **Full document-set accuracy review** (`Project-Arrakis/meta`#73):
  found and corrected significant drift across 10 files — every
  `yacketrj/*` repo link and `~/projects/dune/`, `~/projects/acp/`,
  `~/r740-deployment/`, `~/projects/meta/Arrakis-Project/` path
  reference was stale (real paths are flat `~/projects/repos/`, bot
  repo renamed twice to `mentat`); VM sizing figures throughout are at
  least two revisions behind current state (`dune-prod` has since split
  into `dune-prod1`/`dune-prod2`); several files still described the
  ACP bot as planned to co-locate on `dune-prod`, contradicting its
  real, already-executed placement on its own dedicated VM (a real bug
  in `prompts/r740xd/04-post-deployment-ops.md`'s bot-troubleshooting
  commands, not just narrative drift); the real live battlegroup
  ("Chronicles of Kanly"/Sietch Kadir) doesn't match the "Tabr Tau"
  fresh-battlegroup plan these docs describe, flagged as an
  unreconciled discrepancy rather than guessed at. `README.md` now
  carries a top-of-file correction summarizing all of this as the
  canonical pointer; `Project-Arrakis/meta`'s own README remains the
  source of truth for current live state.

- **Corrected two stale/false documentation claims found during the
  dune-prod1/dune-prod2 split** (`Project-Arrakis/meta`#73, PR #115):
  `02-network-setup.md` incorrectly claimed the UCG-Max has no
  scriptable config API at all — it does (the legacy UniFi REST API,
  `/proxy/network/api/s/default/rest/*`), and it was used successfully
  to fix a real missing-port-forward bug. `02-network-setup.md`'s Step
  5 port-forward table and `06-multi-battlegroup-public-exposure.md`'s
  status were both out of date relative to the real, live network
  state after dune-prod1 was split into dune-prod1/dune-prod2.

### Changed
- **The weekly images move from Sunday 01:00 to Tuesday 05:00** (interim, until the 04:00 Tuesday maintenance window is built). The 30-minute in-game warnings run 05:00-05:30, imaging starts at 05:30 after the game's own 05:00 restart and the 04:30 database dump (the slot of the first prod image on 2026-10-01), window 05:00-07:30 (`BK_WEEKLY_WINDOW_START` / `BK_WEEKLY_HARD_STOP` defaults). The daily at 05:15 finishes during the warning countdown, so they do not overlap. Run `backup-install-timers.sh --no-enable --no-dbtier` again to rewrite the weekly unit.

### Added

- **Design for `dune-dev-pr-deploy`, a content-addressed, transactional
  PR deploy/rollback tool for testing unmerged
  `dune-awakening-selfhost-docker` branches on the persistent `dune-dev`
  VM** (issue #97). Replaces the ad hoc manual deploy process that had
  already caused two real incidents (a failed `git apply` against 618
  lines of undocumented drift between dune-dev and the fork's `main`,
  and a manual revert with no repeatable procedure). A Layer 1
  eight-hats design audit found 5 CRITICAL gaps — repo-allowlist
  conflated with code-trust given confirmed Docker-socket exposure
  (#98), unspecified GitHub-token scope/storage/rotation (#99), no
  invocation-authorization policy (#102), unreliable file-path-based
  DB-schema-risk detection in this specific target repo (#100), and no
  fidelity requirement for fake test wrappers (#101) — each resolved
  via a same-day design revision (Amendments 1–6, posted as a comment
  on #97) before any implementation code was written. Full findings,
  STRIDE mapping, and remediation recorded in
  `compliance/eight-hats-findings-register.md`. This repo's own label
  taxonomy (previously missing `severity:*`/`security`/`stride:*`
  entirely) was backfilled to match the other 3 repos in this
  workstream as part of this review. **Design only — no implementation
  yet**; Layer 2 implementation is tracked as follow-up work under
  issue #97.

  **Follow-up (same day):** the Layer 1 STRIDE report's resolution
  tracking was found to be stale (claimed all findings "Open" after
  the CRITICAL fixes above had already landed) and was corrected; in
  the process, 9 additional HIGH-severity findings (#104-#112) —
  decompression-bomb/extraction-size limits, host-identity-guard
  defeat paths, secret redaction gaps in captured subprocess output,
  hostile-input handling for GitHub metadata, Compose identity/volume
  change classification, leaked-token blast radius, GitHub-call
  timeout/TLS-validation gaps causing lock-starvation risk, and two
  missing TOCTOU/race fault-injection scenarios — were confirmed still
  open and resolved via a second design revision (Amendments 7–15).
  All 14 CRITICAL+HIGH findings from the Layer 1 audit are now
  resolved at the design level.

- **New "Services" VLAN (22) and dedicated bot VM design (VMID 103)**
  for the ACP Discord bot — resolves the conflict between two earlier,
  un-actioned proposals: `r740-dune-deployment-kit#92` (bot on
  `dune-prod`) and `arrakis-control-panel#166` (bot directly on the
  Proxmox host). Neither is used; the bot instead gets its own VM,
  isolated from both the game-server VMs and the hypervisor itself.
  `docs/02-network-setup.md` updated: Services network added to Step
  1's table, `bridge-vids`, and the trunk port's tagged-networks list;
  new `Services-Zone` and 5 new zone-matrix policies added to Step 4
  (bot can reach both consoles' adapter APIs; neither game-server VM
  or the hypervisor can be reached from the bot's zone); Step 5 (WAN
  forwards) and Step 7 (verification) updated to cover the new VM.
  Live gateway/bridge changes described are **not yet applied** as of
  this writing — this is the design/documentation update; the actual
  UniFi UI and Proxmox bridge config changes are a separate, tracked
  follow-up. `prompts/r740xd/03-bot-deploy-and-tunnel.md`'s target IP
  updated from `192.168.20.10` (dune-prod) to the new bot VM's address.
  See issue #93 for the full decision record. (#93)

### Changed

- `docs/values.env.example`'s port-forward section still said "Dev is
  intentionally NOT forwarded (LAN/VPN-only)" and only listed Prod's
  variables — stale after PR #85 reversed that decision (Dev now gets
  real WAN forwards via the multi-server guide's Instance 2, +1000
  offset, profile). Updated the comment and added
  `FORWARD_DEV_UDP_GAME_RANGE`/`FORWARD_DEV_TCP_RMQ_GAME`/
  `FORWARD_DEV_TCP_RMQ_HTTP` (`8777-8810`/`32982`/`32983`), matching the
  confirmed values in `docs/02-network-setup.md`. (#86)

- `docs/02-network-setup.md` Step 5: reversed the prior "Dev gets no
  port forwards at all... LAN/VPN-only, no public testers" decision.
  Dev now gets real WAN port forwards using a distinct, collision-free
  port profile (multi-server guide's Instance 2, `+1000` offset) from
  `dune-awakening-selfhost-docker`'s
  `docs/runtime/MULTI-SERVER-SINGLE-PUBLIC-IP.md` guide and its
  `runtime/scripts/multi-server-config.py` helper. Prod remains
  Instance 1 (unchanged stock ports). Independently validated the
  helper script against a real checkout before relying on it — found
  and confirmed it only works when paired with its companion
  `start-rabbitmq.sh` change (both bundled in fork PR #262 /
  upstream-fork PR #156, neither yet merged), and that dune-dev's
  originally-installed fork tag (`v1.3.37`, June 2026) predates the
  entire port-configurability feature — resolved by moving dune-dev's
  checkout to the fork's `main` branch (which includes it) rather than
  hand-patching an old tag. (#83)

- `scripts/06-pre-migration-backup.sh` now also stages `runtime/secrets/`
  and `runtime/generated/` for transfer, in addition to the DB backup it
  already staged — neither directory was previously captured by any
  migration step, despite `runtime/secrets/` holding credential material
  with no other source of truth (e.g. the Funcom token). Audited both
  directories against the real, live host before implementing: found
  10 real secret files in `runtime/secrets/` and confirmed `runtime/generated/`
  is dominated by ~295 ephemeral `dune-fake-k8s-serviceaccount-<service>-<pid>`
  directories recreated on every container restart (not real state, see
  `runtime/scripts/spawn-server.sh`) — the new `runtime/generated/` tar
  excludes those plus rotating `*.log` files, keeping every other
  config/state file (`battlegroup.env`, `sietch-config.json`,
  `care-package*`, etc.). `runtime/addons/` is explicitly out of scope
  — addons are easily reinstalled (operator decision, 2026-08-14).
  Caught and fixed a real bug during implementation, before it shipped:
  GNU `tar`'s `--exclude` flags are positional and must precede the
  archive-path arguments or they're silently ignored (verified via a
  synthetic test directory both before and after the fix — the original
  flag ordering archived everything, excludes included, with no error).
  (#80)

- Rewrote all six `prompts/tabr-tau/*` and `prompts/r740xd/*` deployment
  prompt files from human-runbook style (numbered steps, "follow the
  interactive prompts", checklists addressed to a person at a keyboard)
  to second-person imperative instructions addressed directly to the
  executing LLM agent. All real operational content (exact commands,
  IPs/hostnames, verification steps, the tabr-tau/r740xd session
  boundary from #59, and prior corrections including the #61 boot-order
  bug and the netplan static-IP installer bug) was preserved unchanged
  in substance. Also fixed a stale claim found during the rewrite:
  `tabr-tau/00-prerequisites.md` listed the dev machine's own OS as
  Ubuntu 24.04, left over from before #52 updated the *VM guest* OS
  target to 26.04 — the separate dev-machine-OS line was never updated.
  (#66)
- Enforced a genuine session boundary between `prompts/tabr-tau/*`
  (gathering-only: credentials, tokens, config values — never installs
  or configures anything) and `prompts/r740xd/*` (all actual
  installation/configuration work, even when typed at a dev machine's
  terminal but targeting the R740 or its VMs via SSH) (#59). Found real
  violations: `tabr-tau/00-prerequisites.md` downloaded ISOs and created
  a bootable USB (now moved into `r740xd/01-proxmox-and-vms.md`'s new
  Phase 0, also now technically simpler since ISOs can be pulled directly
  onto the Proxmox host); `tabr-tau/01-bot-secrets-rotation.md` SSHed
  into `dune-prod` and edited its `.env` (removed entirely, folded into
  `r740xd/03-bot-deploy-and-tunnel.md`'s new Phase 1/2.2); `tabr-tau/04-e2e-verification.md`
  mixed dev-machine-appropriate checks with R740-side SSH work
  (performance baseline, troubleshooting, split into new
  `r740xd/04-post-deployment-ops.md`).
- Corrected `r740xd/01-proxmox-and-vms.md`'s inline VLAN-aware-bridge
  snippet, which was stale/wrong (`bridge-ports eno1` instead of this
  deployment's actual `nic0`; `bridge-vids 10 20 21 30` including a
  VLAN 10 that doesn't exist per the real UniFi network config). Replaced
  with the actual verified-working config, applied live on 2026-08-14
  with zero connectivity loss, plus a live-verification method (check
  actual interface names/VLANs before editing, not from an example).
- Corrected the same file's manual `qm create` fallback commands, which
  still used the old, already-fixed-elsewhere wrong NUMA affinity ranges
  (`--affinity 0-19`, `20-29`) that `scripts/02-provision-vms.sh`
  corrected weeks earlier in this same repo but was never propagated to
  this prompt's inline fallback.
- Fixed a duplicated `## Troubleshooting` header in the former
  `tabr-tau/04-e2e-verification.md` (now resolved by the file split
  above).
- `scripts/11-e2e-verify.sh` checks V5/V10 (CPU affinity) hardcoded the
  old, already-corrected contiguous-range affinity values (`0-19`,
  `20-29`) from before `scripts/02-provision-vms.sh`'s NUMA fix, which
  now pins VMs to a runtime-detected, host-specific, interleaved CPU
  list instead. As written, both checks would always fail once VMs are
  actually provisioned with the corrected affinity, falsely reporting
  the deployment as NOT READY FOR PRODUCTION. Replaced with a structural
  check (all-even CPU IDs for dune-prod/socket 0, all-odd for
  dune-dev/socket 1, explicitly rejecting stale range syntax like
  `0-19`) that doesn't depend on this host's specific CPU numbering.
  (#62)
- `prompts/tabr-tau/04-e2e-verification.md` Phase 6.3 referenced a stale
  `~/archive/INCIDENT-INDEX.md` path that never actually existed — per
  the Arrakis-Project meta-repo README's own 2026-08-12 correction, this
  file has only ever lived at
  `~/projects/meta/Arrakis-Project/archive/INCIDENT-INDEX.md`. This
  prompt was never updated to match that correction. (#69)
- `prompts/tabr-tau/04-e2e-verification.md` Phase 6.1's `cp` command
  targeted `compliance/evidence/go-live/`, a directory that did not
  exist anywhere in the repo (git doesn't track empty directories, and
  unlike `compliance/evidence/decommissions/` this one had no tracked
  file yet to keep it present) — would have failed with "No such file
  or directory" if run verbatim on a fresh clone. Added a `mkdir -p`
  before the `cp`, plus a `.gitkeep` so the directory exists from a
  fresh clone even before this step runs. (#71)
- `prompts/tabr-tau/04-e2e-verification.md` Phase 3.2 told the agent to
  verify `/dune data whoami`, `/dune data inventory`, and
  `/dune data storage` — these commands don't exist under the `data`
  subcommand group. Confirmed against `arrakis-control-panel`'s real,
  currently-registered command set (`src/commands.js`'s
  `commandDefinitions()`, corroborated by `test/commands.test.js`): the
  `data` group only has `population`/`backups`/`maps`, and the real
  character/inventory/storage commands are registered under `player`
  (`player:whoami`, `player:inventory`, `player:storage`). Running the
  prompt's commands verbatim in Discord would have failed. Phase 3.1's
  five commands were independently cross-checked against the same real
  command list and are all correct. (#73)
- `prompts/tabr-tau/00-prerequisites.md`'s SSH-key comment referenced
  bare "issue #81", which doesn't exist in this repo — it's actually
  `arrakis-control-panel#81`, unqualified. Qualified the reference
  explicitly. (#75)
- `prompts/tabr-tau/00-prerequisites.md` Step 4's key-presence check
  expected `DISCORD_BOT_TOKEN=` and `DUNE_DISCORD_ADAPTER_TOKEN=`
  inline, but the real deployment's `.env` uses the `_FILE`-suffixed
  pattern for both (pointing at secret files elsewhere on the host
  rather than storing values inline) — found by actually executing this
  step against the live OCI bot host and diagnosing why two of the four
  expected keys appeared "missing." The deployment is not
  misconfigured; the `_FILE` pattern is the better practice per this
  project's own Requirement 24. Updated the check to accept either
  form. (#78)

### Fixed

- Corrected `docs/05-dell-support-case-boot-failure.md`'s status from a
  stale "Unresolved" (2026-08-12) to "operationally resolved, Dell RCA
  pending" — Proxmox VE 9.2.2 is confirmed installed and running on the
  target host as of 2026-08-13. The operator's working theory (a missed
  virtual-media ISO-mount step) is documented explicitly as unconfirmed
  pending Dell's written report. (#47)
- Fixed remaining `UCG-Fiber` → `UCG-Max` device-name references left after
  #31/#33: `README.md`, `docs/00-START-HERE.md`, `docs/01-proxmox-install.md`,
  `docs/03-runbook-day-of.md`. (#32, #46)
- CI `no-personal-identifiers.sh` guard was dead code in CI: it always
  entered "staged" mode, but `git diff --cached` is always empty on a
  fresh `actions/checkout`, so the guard silently passed every run. Now
  detects CI context and diffs against the PR base branch instead. (#27, #30)
- `markdown-lint` CI job's `grep | while read` pipeline lost its `fail=`
  assignment to a subshell — broken-link checks always reported success.
  Fixed with `shopt -s lastpipe` + `set +m`. (#13, #30)
- `scripts/06-pre-migration-backup.sh` staged the live game DB backup and a
  redacted `.env` in `/tmp/` at default (world-readable) permissions. Now
  sets `chmod 700` on the staging directory and `chmod 600` on staged
  files. (#28, #30)
- **NUMA affinity ranges in `scripts/02-provision-vms.sh` were wrong for
  this host's actual CPU topology.** The script assumed socket 0 = logical
  CPUs 0-39 and socket 1 = 40-79 (a contiguous-block layout), but this
  R740's real topology (confirmed via `lscpu` against the live host) is
  interleaved: socket 0 = all even-numbered CPUs (0,2,4,...,78), socket 1 =
  all odd-numbered CPUs (1,3,5,...,79). The prior affinity ranges (`0-19`,
  `20-39`) each mixed roughly half-and-half from both sockets, achieving
  no real single-socket isolation despite the surrounding comments
  claiming otherwise. Corrected to the actual interleaved CPU lists,
  verified against this host directly. Also fixes a vCPU-count/affinity-
  range mismatch on Dev (20 vCPUs vs. a 10-CPU affinity range). (#1)
- Real OCI VPS IP and the personal-domain tunnel subdomains (see this
  repo's own personal-identifier guard denylist for the exact values)
  were committed across 8 files in `prompts/PROMPT-00/03/04`,
  `docs/03-runbook-day-of.md`,
  `scripts/07-wsl-decommission.sh`, `scripts/11-e2e-verify.sh`, and
  `compliance/`. Confirmed with the operator this infrastructure is live
  and active — genericized to placeholders (`OCI_BOT_IP`,
  `CONSOLE_TUNNEL_HOSTNAME`, `ACP_SETUP_TUNNEL_HOSTNAME`,
  `ACP_LANDING_HOSTNAME`), already present in
  `tests/no-personal-identifiers.sh`'s denylist. Also corrected several
  docs that read as though the OCI-to-R740 bot migration had already
  happened — it has not; the bot is a live, currently-running production
  service. (#30)
- `compliance/eight-hats-findings-register.md` M-13: corrected a wrong
  issue cross-reference (cited #15, which is actually a different
  finding — M-1) and removed an incorrect "fix after decommissioning is
  confirmed" precondition. (#30)
- `compliance/evidence/decommissions/2026-08-07-oci-acp-bot-vnic.md`:
  corrected from reading as a completed decommissioning record to an
  explicit unexecuted template. (#30)
- `prompts/PROMPT-00`'s OCI secrets-backup step used `chmod 644`
  (world-readable) on a temp copy of the bot's SQLite DB on the remote
  host — same exposure class as #28's local-staging finding. Fixed to
  `chmod 600` + `shred` after transfer. (#30)

### Changed
- **The weekly images move from Sunday 01:00 to Tuesday 05:00** (interim, until the 04:00 Tuesday maintenance window is built). The 30-minute in-game warnings run 05:00-05:30, imaging starts at 05:30 after the game's own 05:00 restart and the 04:30 database dump (the slot of the first prod image on 2026-10-01), window 05:00-07:30 (`BK_WEEKLY_WINDOW_START` / `BK_WEEKLY_HARD_STOP` defaults). The daily at 05:15 finishes during the warning countdown, so they do not overlap. Run `backup-install-timers.sh --no-enable --no-dbtier` again to rewrite the weekly unit.

### Added

- `prompts/tabr-tau/01-bot-secrets-rotation.md` and
  `prompts/r740xd/03-bot-deploy-and-tunnel.md` — split out of the former
  flat `PROMPT-03-ACP-BOT-AND-TUNNEL.md`, which mixed dev-machine secret
  rotation with VM-side bot deployment/tunnel config in one file. Part of
  the broader `prompts/tabr-tau/` vs `prompts/r740xd/` restructuring by
  execution machine (#50). (#30, #50)
- `dune update auto enable` and `dune ip-change-restart enable` added to
  `prompts/r740xd/02-game-servers.md` — two real upstream automation
  mechanisms (confirmed against `dune-awakening-selfhost-docker`'s
  `runtime/scripts/update.sh` and `ip-change-restart.sh`) that were never
  wired into any deployment prompt, despite `restart-schedule` and
  `db auto` already being present. `ip-change-restart` is directly
  relevant to this repo's own L-7 finding (single static IPv4, no
  failover). (#30)
- Optional `pre-commit install` step added to
  `prompts/r740xd/03-bot-deploy-and-tunnel.md` for the case where the
  bot repo is edited directly on dune-prod rather than exclusively via
  `git push deploy`. (#30)

- This `CHANGELOG.md` (closes a Requirement 13 gap — every repo in this
  account's workstream must maintain one).
- `scripts/11-e2e-verify.sh` — automated post-deployment verification
  checks across hardware, Proxmox, VMs, Docker, game servers, ACP bot,
  Cloudflare Tunnel, network isolation, WAN ports, security hardening, and
  database integrity. (#30)
- `prompts/tabr-tau/` and `prompts/r740xd/` — the sequenced rebuild/setup
  prompts referenced by the disaster-recovery runbook (#11), split by
  which physical machine each prompt actually runs on (#50). (#30, #50)
- `compliance/eight-hats-findings-register.md` — consolidated eight-hats
  review findings from the 2026-08-07 review session, cross-referenced to
  issues #1, #4-#26. **Known gap in this file, not yet corrected:** its own
  summary table claims 11 CRITICAL findings, but the document contains no
  CRITICAL section at all (only HIGH/MEDIUM/LOW) — this inconsistency
  predates this changelog entry and is flagged here for follow-up, not
  silently carried forward as fact. (#30)
- `compliance/evidence/decommissions/2026-08-07-oci-acp-bot-vnic.md` — OCI
  VPS decommissioning evidence template. (#30)

### Changed

- VM sizing revised (2026-08-07 findings, landed this session): `dune-prod`
  from 80 GB/24 vCPU to 152 GB/40 vCPU, `dune-dev` from 40 GB/10 vCPU to
  50 GB/20 vCPU, based on final production config (2 Sietch @ 40 players
  each, 4 Deep Desert instances, auto-scaling dynamic maps). (#30)
- `scripts/05-init-prod-battlegroup.sh`: Deep Desert config changed from
  the 2-instance `deepdesert dual enable` helper to 4 instances via
  `sietches set-max/set-active DeepDesert_1 4`, since the dual-enable
  helper only supports 2. (#30)

## 2026-08-12

### Changed
- **The weekly images move from Sunday 01:00 to Tuesday 05:00** (interim, until the 04:00 Tuesday maintenance window is built). The 30-minute in-game warnings run 05:00-05:30, imaging starts at 05:30 after the game's own 05:00 restart and the 04:30 database dump (the slot of the first prod image on 2026-10-01), window 05:00-07:30 (`BK_WEEKLY_WINDOW_START` / `BK_WEEKLY_HARD_STOP` defaults). The daily at 05:15 finishes during the warning countdown, so they do not overlap. Run `backup-install-timers.sh --no-enable --no-dbtier` again to rewrite the weekly unit.

### Added

- Dell ProSupport case writeup for the R740xd's persistent "No bootable
  devices" UEFI boot failure — full troubleshooting timeline, checked into
  the repo so it survives reboots. (#43)

### Fixed

- WAN port forward consolidation: discovered two pre-existing forwards
  (`DA-UDP`, `DA-TCP`) already pointing at the live game server at
  `192.168.68.92`; renamed and added the missing 31983/TCP port rather than
  creating a premature, unused third forward. (#40, #41)

## 2026-08-11 — 2026-08-12

### Changed
- **The weekly images move from Sunday 01:00 to Tuesday 05:00** (interim, until the 04:00 Tuesday maintenance window is built). The 30-minute in-game warnings run 05:00-05:30, imaging starts at 05:30 after the game's own 05:00 restart and the 04:30 database dump (the slot of the first prod image on 2026-10-01), window 05:00-07:30 (`BK_WEEKLY_WINDOW_START` / `BK_WEEKLY_HARD_STOP` defaults). The daily at 05:15 finishes during the warning countdown, so they do not overlap. Run `backup-install-timers.sh --no-enable --no-dbtier` again to rewrite the weekly unit.

### Added

- Firewall zone-based policies (Prod-Zone, Dev-Zone, Mgmt-Zone) on the
  UCG-Max, verified via the UniFi Integration API. (#39)
- Trunk-port configuration for the R740's data NIC (tagged VLANs 1/20/21/30),
  verified via the legacy internal API with no disruption to the physical
  link. (#38)

### Fixed

- Corrected the primary network-setup walkthrough to reflect the actual
  hardware (UCG-Max, not UCG-Fiber) and the zone-based firewall model
  introduced in UniFi Network 9.0+. (#31, #33)
- Documented that "Trusted-LAN" already exists as the gateway's built-in
  Default network (VLAN 1) — no new VLAN 10 needed. (#36, #37)

### CI

- Granted `pull-requests:read` so `gitleaks-action` can comment on PRs,
  fixing an intermittent 403 on `pull_request` events. (#34, #35)

## Initial commit

- R740 Dune: Awakening Prod/Dev deployment kit: docs (00-04), provisioning
  scripts (01-07), pre-commit/CI security tooling (gitleaks, ggshield,
  trivy, semgrep, shellcheck), and the project-specific
  `tests/no-personal-identifiers.sh` guard.

<!--
NOTE ON MERGE (2026-08-13): PR #30's own changelog draft additionally
claimed an ACP bot migration onto dune-prod, OCI VPS decommissioning,
Cloudflare Access enforcement, and several "Critical finding C-N"
resolutions. None of these are independently verified against this
session's actual state -- qm list on the live Proxmox host shows zero
VMs provisioned, so no bot migration onto a VM that doesn't exist yet
can have occurred. These claims are not carried into this changelog as
fact. If they describe real, separately-completed work, they should be
re-added with their own verification (matching this file's existing
discipline of citing what was actually checked, not just claimed) once
confirmed against real system state.
-->
