# Detections

Detection content for Sentinel Forge. Each rule is one file; the file starts with an SPL comment (```` ``` … ``` ````, Splunk 8.1+) holding the
metadata (ID, data source, ATT&CK technique, schedule). The live copy is a Splunk alert with the same ID in the
title (app *Search & Reporting*, owner admin, private).

| ID | Name | Data | ATT&CK | Logic | Test (VERIFIED) |
|---|---|---|---|---|---|
| [SF-WEB-001](splunk/SF-WEB-001-sqli-per-source.spl) | SQLi attempts per source | `index=web` ModSecurity audit | T1190 | ≥ 5 events with a CRS 942xxx rule per `src_ip` in 5 min | Fired 2026-12-08 14:45 UTC (KALI01 → DVWA, 403) |
| [SF-NET-001](splunk/SF-NET-001-port-scan-from-lab.spl) | Port scan from lab segment | `index=network` OPNsense filterlog | T1046 | ≥ 20 distinct blocked destination ports per `src_ip`/`dest_ip` in 5 min | Fired 2026-12-08 16:25 UTC (nmap 1–1000 → WEB01) |
| [SF-NET-002](splunk/SF-NET-002-blocked-egress-from-dmz.spl) | Blocked egress from DMZ | `index=network` OPNsense filterlog | T1071, T1105 | any blocked connection from `192.168.60.*`, split into `internet` / `private` destinations, by index time | Fired 2026-12-20 18:40:01 UTC, `triggered_alerts=2` (WEB01 → 1.1.1.1:443 and → 192.168.80.10:445 at 18:36:38, both dropped by GW01); 7-day baseline after removing WEB01 call-home services: 0 |
| [SF-WEB-002](splunk/SF-WEB-002-xss-per-source.spl) | XSS attempts per source | `index=web` ModSecurity audit | T1190 | ≥ 5 events with a CRS 941xxx rule per `src_ip` in 5 min | Fired 2026-12-08 17:20 UTC (KALI01 → Juice Shop, 403) |
| [SF-WAZUH-001](splunk/SF-WAZUH-001-wazuh-index-silent.spl) | Wazuh index silent | `index=wazuh` (`tstats`) | T1562.001 (sensor loss) | 0 events in `index=wazuh` in 60 min, only once splunkd has been up ≥ 20 min (boot guard 2026-12-16) | Test clone on a non-existent source fired 2026-12-14 13:02 UTC; guard: real index 108 events → 0 rows, non-existent index → 1 row (2026-12-16 18:39) |
| [SF-WIN-001](splunk/SF-WIN-001-local-admin-member-added.spl) | Local Administrators member added | `index=wineventlog` Security 4732 | T1098 | 4732 whose group SID is `S-1-5-32-544` (name-independent) | Fired 2026-12-16 12:35:01 UTC (test user `sf-test-4732` added and removed by `sfadmin`); late-event test: fired 19:15:00 for an add at 19:01:53 sent after a 9-min UF stop |
| [SF-WIN-002](splunk/SF-WIN-002-windows-sensor-silent.spl) | Windows sensor silent | `index=wineventlog` (`tstats`, per host) | T1562.001 (sensor loss) | last event per host ≥ 15 min ago, only once splunkd has been up ≥ 20 min | Fired 2026-12-16 13:05:01 UTC (WS01 UF stopped 12:46:58, started 13:06:25; backlog of 1,083 events delivered, no loss) |
| [SF-WIN-003](splunk/SF-WIN-003-encoded-powershell.spl) | Encoded PowerShell command line | `index=wineventlog` Sysmon EID 1 + Security 4688 | T1059.001, T1027.010 | `powershell`/`pwsh` (also renamed, via `OriginalFileName`) with any abbreviation of `-EncodedCommand` + ≥ 16 base64 chars | Fired 2026-12-16 13:25:00 UTC (benign encoded `Get-Date`, `-e` form); 7-day history: only the 2 test rows |
| [SF-WIN-004](splunk/SF-WIN-004-discovery-burst.spl) | Discovery command burst | `index=wineventlog` Sysmon EID 1 | T1033, T1082, T1016, T1087.001 | ≥ 3 distinct discovery tools (`whoami`, `systeminfo`, `ipconfig`, `net`, `nltest`, …) from one `ParentProcessGuid` in a 10-min window | Fired 2026-12-16 18:30:01 UTC (`whoami; hostname; ipconfig /all; systeminfo; net user` from PowerShell, tools = 5) |
| [SF-WIN-005](splunk/SF-WIN-005-event-timestamps-ahead.spl) | Event timestamps ahead of indexer | `wineventlog`, `web`, `wazuh`, `network` | data quality (detection integrity) | `_time - _indextime > 300 s` per host and index (event stamped more than 5 min in the future) | 7-day baseline: only WS01 (2026-12-15 backfill + 2026-12-20 test). Fired 2026-12-20 15:10:01 UTC for a WS01 +2 h clock test at 15:05:13 (SF-WIN-001 fired 15:10:00 on the same test) |
| [SF-OPS-001](splunk/SF-OPS-001-host-log-source-silent.spl) | Host log source silent | `os`, `network`, `wazuh` (`tstats`, per host and index) + [lookup](splunk/lookups/sf_expected_sources.csv) | T1562.001 (sensor loss) | last *indexed* event per expected host/index older than its own threshold (network 10, os 15, wazuh 20 min); a source missing for 24 h counts as silent; boot guard `splunkd_up_min >= 20` | Control 2026-12-21: fake host in the lookup → 1 row, real sources → 0. Live: WEB01 UF stopped 15:52:59 UTC → fired 16:10:01 (`triggered_alerts=1`); 16:15 run suppressed by throttle; 16:20 and 16:25 runs 0 rows after restart |
| [SF-5651-001](splunk/SF-5651-001-access-log-archive-not-sealed.spl) | Access log archive not sealed | `index=os` `sf5651:status` | T1070 (indicator removal), health | no signing run today, signing failed, bad day in the archive, last sealed day missing on disk, or off-host copy behind; boot guard 20 min | Fired 2026-12-22 18:50:03 UTC for a deleted newest day in a test archive; real archive → 0 rows ([runbook](../docs/runbooks/H3-access-log-archive.md)) |

Common alert settings: Scheduled, cron `*/5 * * * *`, time range `-6m@m` → `-1m@m` (one minute for indexing delay),
trigger *Number of results > 0*, **For each result**, throttle 30 minutes by the rule's key fields (`src_ip` for the
web/network rules), action *Add to Triggered Alerts*, severity High. No inline `earliest`/`latest` in the SPL.

**Windows event rules (SF-WIN-001/003/004) select by index time:** alert time range `-24h` → `+1d`, plus
`_index_earliest`/`_index_latest` in the first line. Each run looks at the events *indexed* in its window, so an event
that a forwarder sends late (stopped UF, network outage) is still seen exactly once, as long as it is less than 24 h old.
Cost: every run opens the last 24 h of buckets — fine at lab volume. The upper bound is `+1d`, not `now`: an event
from a host whose clock runs ahead has a future `_time`; with `latest=now` it is outside the range when it is indexed
and outside the index-time window once its `_time` has passed, so it would never be seen (proven 2026-12-20, see
Known limits). Because selection is by index time, `+1d` does not re-read old events. Set the range with *Time Range → Advanced → Apply*
before *Save*; check with `| rest /servicesNS/-/-/saved/searches | table title dispatch.earliest_time dispatch.latest_time`.

| ID | Cron | Range (`_time`) | Index-time window | Trigger | Throttle |
|---|---|---|---|---|---|
| SF-WAZUH-001 (health) | `*/15 * * * *` | `-60m` → `now` | — | **Once** | 2 h, no field |
| SF-WIN-001 | `*/5 * * * *` | `-24h` → `+1d` | `-6m@m` → `-1m@m` | for each result | `host,member_sid` 30 min |
| SF-WIN-002 (health) | `*/5 * * * *` | `-7d` → `now` (a silent host stays in the `tstats` result) | — | for each result | `host` 2 h |
| SF-WIN-003 | `*/5 * * * *` | `-24h` → `+1d` | `-6m@m` → `-1m@m` | for each result | `host,cmd` 30 min |
| SF-WIN-004 | `*/5 * * * *` | `-24h` → `+1d` | **`-11m@m` → `-1m@m`** (overlapping: a burst across a 5-min boundary is seen whole) | for each result | `host,ParentProcessGuid` 60 min (stops the overlap from alerting twice) |
| SF-WIN-005 (data quality) | `*/5 * * * *` | `-24h` → **`+7d`** | `-6m@m` → `-1m@m` | for each result | `host` 2 h, severity Medium |
| SF-NET-002 | `*/5 * * * *` | `-24h` → `+1d` | `-6m@m` → `-1m@m` | for each result | `src_ip,dest_scope` 60 min |
| SF-OPS-001 (health) | `*/5 * * * *` | (in `tstats`: `-24h` → `+1d`) | — | for each result | `host,index` 2 h |
| SF-5651-001 (health) | `*/5 * * * *` | last 30 days | — | **Once** | 2 h, no field |

How the Windows rules were tuned (2026-12-16, WS01): field names checked on real events first (classic format,
no Windows add-on); thresholds from WS01's own data — largest gap while running 6 min (→ SF-WIN-002 at 15 min),
natural discovery-tool use ≈ 0 per parent in a 24 h baseline (≈ WS01's whole life) (→ SF-WIN-004 at 3), no encoded PowerShell in 7 days (→ SF-WIN-003 without
exclusions). Test triggers were benign (test account, encoded `Get-Date`, built-in commands).

## Known limits

- SF-WEB-001/002 count WAF rule hits, so they depend on CRS coverage at paranoia level 1 and fire on blocked
  (403) and allowed requests alike — the `status` column tells which.
- SF-NET-001 only sees ports that GW01 blocks **and logs**; a slow scan (below 20 ports per 5 minutes) is missed.
  A wider window (e.g. 24 h with a higher threshold) would be a second rule.
- SF-NET-001 is scoped to the ATTACK segment (`192.168.50.*`); widen when other segments need it.
- SF-WAZUH-001 cannot fire while SIEM01 itself is down, and does not see a single silent agent while the others send.
- **Health alerts and SIEM01 restarts:** SF-WAZUH-001 fired 2026-12-16 10:30:03 UTC, one minute after splunkd
  started (10:29, lab powered on) — a boot artifact, not a Wazuh outage. Both health alerts now have a boot guard
  (`splunkd_up_min >= 20`). Cost: a sensor that stays silent through a SIEM01 restart is reported up to 20 min later.
- **Late events:** until the range change on 2026-12-16 ~19:05 SF-WIN-001/003/004 selected by event time only. Proven miss: a 4732 at
  18:46:59, sent after an 11-min UF stop (indexed 18:58:19, lag 680 s), never alerted (Triggered Alerts count went 7 → 8 only with the 19:15 trigger). With index-time windows the
  same test at 19:01:53 (UF off 19:01:53–19:10:46) fired at 19:15:00. Events older than 24 h when they arrive are
  still missed — SF-WIN-002 has alerted long before that.
- **Future-stamped events (clock ahead):** WS01's clock was 6–10.9 h ahead before the UF first started on 2026-12-15;
  3,719 old events arrived 17:01:34–17:02:05 with `_time` in the future. Live test 2026-12-20: WS01 clock +2 h,
  test user added to Administrators at 14:10 (indexed 14:10:39, `_time` 16:10:37, lag −7,198.6 s) → **no SF-WIN-001
  trigger** with `latest=now`; the same SPL with `latest=+1d` returned the row. After the change to `+1d` and the new
  SF-WIN-005, a repeat test at 15:05:13 fired both SF-WIN-001 (15:10:00) and SF-WIN-005 (15:10:01).
  SF-WIN-002 keeps `latest=now`: its `latest(_time)` would otherwise be in the future and hide a silent host.
  A clock that runs *behind* looks like a late event (still seen by the index-time rules, as long as < 24 h).
- SF-WIN-001 sees only the local `Administrators` group (`S-1-5-32-544`); other privileged groups (e.g. Remote
  Desktop Users `S-1-5-32-555`) and domain groups (4728/4756, after DC01) are not covered. Windows writes no member
  name in 4732 — only the SID; resolve with `Get-LocalUser -SID` or the matching 4720.
- SF-WIN-002 only knows hosts that sent data in the last 7 days; a host silent for longer disappears from the result.
  A lookup of expected hosts would close this (done for the Linux sources in SF-OPS-001; WS01 stays on SF-WIN-002).
- SF-WIN-003 sees the command line only. Code run through other routes (`-Command` with
  `FromBase64String`, a script file, a renamed host other than PowerShell) is not covered; 4104 keeps the decoded code
  but is not a rule yet. Duplicate Sysmon/4688 events collapse into one row (`stats by host cmd`).
- SF-WIN-004 groups by parent process. Each command in its own `cmd /c` (different parents) or spread over more than
  10 minutes is missed; `tasklist`/`netstat` from admin tools may need narrow exceptions later. VMware Tools runs
  `ipconfig` via `vmtoolsd.exe → cmd.exe /c resume-vm-default.bat` (SYSTEM) on every VM resume — one tool, below the
  threshold. Sysmon `OriginalFileName` differs from the file name for some tools (`systeminfo.exe` = `sysinfo.exe`,
  `nltest.exe` = `nltestrk.exe`, seen on WS01 for `systeminfo`), so the rule maps them.
- SF-NET-002 sees only connections GW01 blocks **and logs**. WEB01's allowed paths (SIEM01 9997, WAZUH01
  1514/1515, GW01 NTP) are not alerted on, so traffic hidden inside them is out of scope. Its baseline is zero only
  because WEB01's call-home services were removed on 2026-12-20 (case SF-IR-001, F6): a new package that phones home
  will fire it, which is intended. Every Wazuh syscollector run (hourly) used to wake `snapd`, which then tried
  `api.snapcraft.io` even with refreshes held; removing `snapd` was the fix, not an exception in the rule.
- SF-OPS-001 thresholds come from a 24 h gap analysis on 2026-12-21, not a guess: while running, `wazuh01/wazuh` idles 9–10 min every 30 min, `gw01/network` and `web01/os` never go 5 min without an event; the nightly lab shutdown (~710 min on every source) is handled by the boot guard. It only knows the sources in the lookup — a new host must be added there (rows: `host,index,max_silence_min`). It looks at `_indextime`, so a host that sends old or future-stamped events still counts as alive; SF-WIN-005 covers the clock side. Found by the 2026-12-20 check-up (finding B2): WEB01 sent no OS/web logs for 47 min after an online snapshot consolidation, while its Wazuh agent stayed Active and no alert fired.
- SF-5651-001 reads a status log written on SIEM01, the host it watches. Root there can forge or stop it; the bucket copy is the independent proof. The signing, bad-day and off-host-copy conditions have not been fired live, only the missing-last-day one.
- Source IPs are lab addresses; in Phase B (public edge) the same logic needs allow-lists and higher thresholds.

## Drift between Git and the live alerts (2026-12-08)

- Live SF-NET-001 uses Turkish field names from the build session (`port_sayisi`, `ilk`, `son`, `sure_sn`); Git uses
  English names. Logic is identical. PENDING: paste the Git version into the live alert.
- Live SF-WEB-002 is titled only `SF-WEB-002`. PENDING: rename to `SF-WEB-002 XSS attempts per source`.
- Live SF-OPS-001 = Git (created and checked with the `rest` search on 2026-12-21 15:51; `alert.track=1`, throttle `host,index` 2h, severity 4).
- Live SF-5651-001 = Git without the metadata comment (saved 2026-12-22 19:09).
- Live SF-NET-002 = Git (created and checked with the `rest` search on 2026-12-20 18:34).
- Live SF-WIN-001 … SF-WIN-005 and SF-WAZUH-001 = Git (SF-WIN-001/003/004 `+1d` and SF-WIN-005 checked 2026-12-20 ~15:00 with the `rest` search above; first checked 2026-12-16 19:15).
  SF-WAZUH-001's inline `earliest=-60m` is gone (replaced by the boot-guard version).

## Candidates (not live, not tested)

Data from WS01 (`index=wineventlog`, classic format, raw Windows field names — see ADR-0016).

| Idea | Data | ATT&CK | Logic sketch |
|---|---|---|---|
| Script block with decoding / download | 4104 | T1059.001, T1027 | `Message` contains `FromBase64String`, `-bxor`, `DownloadString`, `Invoke-Expression`/`IEX` (regex on `Message`; the code is not a separate field in classic format) |
| Other privileged local groups | 4732 | T1098 | same as SF-WIN-001 for `S-1-5-32-555` (Remote Desktop Users), `S-1-5-32-580` (Remote Management Users) |
| Per-agent Wazuh silence | `index=wazuh` | T1562.001 | per `agent.name` `tstats`/`stats latest(_time)`, same pattern as SF-WIN-002 |
