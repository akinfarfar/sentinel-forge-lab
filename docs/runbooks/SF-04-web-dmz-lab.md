# SF-04 Runbook: Web attack-and-defense lab (Phase A, internal DMZ)

_Steps 1–5 performed and **VERIFIED 2026-12-07 (UTC)**, steps 6–9 **2026-12-08 (UTC)**, unless marked otherwise._
Design: [ADR-0009](../adr/ADR-0009-web-attack-defense-layer.md). Firewall: [ADR-0010](../adr/ADR-0010-dmz-attack-firewall-policy.md).
SIEM: [ADR-0007](../adr/ADR-0007-splunk-centric-siem.md), [SF-03 runbook](SF-03-siem01-splunk.md). Evidence: [evidence/SF-04](../../evidence/SF-04/README.md).
Detections: [detection/](../../detection/README.md).

Each step: **goal → principle → command → expected → verification → rollback** (+ problems met / lessons).

> Scope: every attack in this runbook targets **lab assets only** (WEB01 in the isolated DMZ) from KALI01 in the
> isolated ATTACK segment. Nothing here is exposed to the internet.

## Result at a glance

| Item | Value | State |
|---|---|---|
| Splunk indexes | `web`, `network` (10 GB cap each), `os` (8 GB), 90 days | VERIFIED |
| Splunk receiving | TCP 9997 (plaintext here; **mutual TLS since 2026-12-09**, see [transport hardening](SF-04-siem01-transport-hardening.md)) | VERIFIED |
| GW01 → SIEM01 syslog | TCP 5514 RFC 5424 → rsyslog → `/var/log/remote/<ip>/` → index `network` (**TLS 6514 since 2026-12-09**, 5514 removed) | VERIFIED |
| Segments | VMnet5 `DMZ` 192.168.60.0/24, VMnet6 `ATTACK` 192.168.50.0/24 (host-only, no host adapter, DHCP off) | VERIFIED |
| GW01 | OPT3 `DMZ` vmx1 .60.254, OPT4 `ATTACK` vmx3 .50.254; rules per ADR-0010 | VERIFIED |
| WEB01 | Ubuntu 24.04.5, 192.168.60.10, Docker stack `sfweb` (2 × ModSecurity/CRS WAF → Juice Shop, DVWA), Splunk UF | VERIFIED |
| KALI01 | Kali 2026.3 (GPG-verified ISO), 192.168.50.10, UTC, NTP via GW01 | VERIFIED |
| WAF mode | `waf-dvwa` **On**, `waf-juice` **On** (with tuning file) | VERIFIED |
| Detections | SF-WEB-001 (SQLi), SF-NET-001 (port scan), SF-WEB-002 (XSS) — each fired once in test | VERIFIED |

---

## Step 1: Splunk indexes and receiving port

- **Goal:** separate indexes per data type and a forwarder port on SIEM01.
- **Principle:** settings live in small, named apps under `/opt/splunk/etc/apps/sf_*`, never in `system/local`, so
  every change is one folder to read, copy into Git later, or delete.
- **Files:**

  `sf_indexes/local/indexes.conf` (one stanza per index; `web` shown):

  ```ini
  [web]
  homePath   = $SPLUNK_DB/web/db
  coldPath   = $SPLUNK_DB/web/colddb
  thawedPath = $SPLUNK_DB/web/thaweddb
  maxTotalDataSizeMB = 10240
  frozenTimePeriodInSecs = 7776000
  ```

  `network` = same with 10240 MB, `os` = 8192 MB.

  `sf_receiver/local/inputs.conf`:

  ```ini
  [splunktcp://9997]
  disabled = 0
  ```

- **Verification:** `splunk btool indexes list web --debug` shows the stanza from `sf_indexes/local`;
  `ss -ltnp | grep 9997` → `splunkd` LISTEN; index directories exist under `/opt/splunk/var/lib/splunk/`.
- **Problems met / lessons:**
  - An empty `btool` output after a multi-line paste behind a `sudo` prompt: the prompt ate the lines. Run
    `sudo -v` first, and use a **positive control** (a query that must return something) before trusting "nothing".
  - Splunk 10 runs the KV store as a co-hosted service on a random local port, so "no 8191 in `ss`" is normal;
    `splunk show kvstore-status` → `ready` is the real check.
- **Rollback:** remove the app folder, restart Splunk.

## Step 2: rsyslog receiver on SIEM01

- **Goal:** accept GW01 syslog on TCP 5514 and write one file per sender and program.
- **Principle:** rsyslog writes to disk and Splunk monitors the files: logs survive a Splunk restart, and the file
  path carries the **sender IP** (`FROMHOST-IP`), which cannot be spoofed in the message header.
- **File `/etc/rsyslog.d/10-sf-remote.conf`** (live file, read 2026-12-09; the `input()` line was removed the same
  day when GW01 moved to TLS 6514 — current copy in [infrastructure/siem01/rsyslog](../../infrastructure/siem01/rsyslog/10-sf-remote.conf)):

  ```text
  module(load="imtcp")
  template(name="SfRemoteFile" type="string" string="/var/log/remote/%FROMHOST-IP%/%PROGRAMNAME:::secpath-replace%.log")
  ruleset(name="sf_remote") {
    action(type="omfile" dynaFile="SfRemoteFile" fileOwner="syslog" fileGroup="adm" fileCreateMode="0640" dirGroup="adm" dirCreateMode="0750")
    stop
  }
  input(type="imtcp" port="5514" ruleset="sf_remote")
  ```

  `/etc/logrotate.d/sf-remote`: daily, rotate 14, compress, `postrotate /usr/lib/rsyslog/rsyslog-rotate`.
  User `splunk` added to group `adm` (read access).
- **Verification:** `rsyslogd -N1` OK; `ss -ltnp | grep 5514` LISTEN; `logger -n 127.0.0.1 -P 5514 -T sftest`
  appears in `/var/log/remote/127.0.0.1/`; `logrotate -d /etc/logrotate.d/sf-remote` OK.
- **Rollback:** delete both files, `systemctl restart rsyslog`.
- **Follow-up (done 2026-12-09):** host firewall on SIEM01, then syslog over TLS on 6514 and removal of 5514 —
  [SIEM01 transport hardening runbook](SF-04-siem01-transport-hardening.md).

## Step 3: GW01 remote logging and Splunk monitor inputs

- **Goal:** GW01 logs (firewall `filterlog` and system) searchable in index `network` with parsed fields.
- **GW01:** *System → Settings → Logging → Remote*: TCP(4), 192.168.70.10, port 5514, RFC 5424. Files appear in
  `/var/log/remote/192.168.70.254/` (`filterlog.log`, `configd.py.log`, `audit.log` …).
- **SIEM01 app `sf_inputs_syslog`:**

  `local/inputs.conf`:

  ```ini
  [monitor:///var/log/remote/*/*.log]
  index = network
  sourcetype = syslog
  host_segment = 4
  blacklist = filterlog\.log$

  [monitor:///var/log/remote/*/filterlog.log]
  index = network
  sourcetype = opnsense:filterlog
  host_segment = 4
  ```

  `local/props.conf` (IPv4 filterlog CSV → CIM-style fields):

  ```ini
  [opnsense:filterlog]
  TRANSFORMS-sf_host = syslog-host
  EXTRACT-sf_filterlog_v4 = filterlog\[\d+\]\s+(?<rule_number>\d*),(?<sub_rule>[^,]*),(?<anchor>[^,]*),(?<rule_label>[^,]*),(?<interface>[^,]*),(?<reason>[^,]*),(?<action>[^,]*),(?<direction>[^,]*),(?<ip_version>4),[^,]*,[^,]*,[^,]*,[^,]*,[^,]*,[^,]*,(?<proto_num>\d+),(?<transport>[^,]*),(?<length>\d+),(?<src_ip>[^,]+),(?<dest_ip>[^,]+)(?:,(?<src_port>\d+),(?<dest_port>\d+))?
  ```

  `metadata/local.meta`:

  ```ini
  [props]
  export = system
  [transforms]
  export = system
  ```

- **Verification:** `index=network sourcetype=opnsense:filterlog action=block | stats count by rule_label src_ip dest_ip dest_port`
  returns the test block (192.168.70.10 → 192.168.70.254:443, label `9ece93bf…`).
- **Problems met / lessons:**
  - First attempt set the filterlog sourcetype with a `props [source::…]` rule: an explicit `sourcetype` in
    `inputs.conf` **wins**, so filterlog arrived as `syslog`. Fix: a separate monitor stanza + `blacklist`.
  - Search-time `EXTRACT` in an app without `export = system` is visible **only inside that app**; index-time
    `TRANSFORMS` are global. Every `sf_*` app with search-time knowledge gets a `local.meta`.
  - `host` comes from the syslog header (`gw01.sf.home.arpa`, via `syslog-host`); the file path keeps the real sender IP.
- **Rollback:** remove the app, restart Splunk; GW01: delete the remote log target.

## Step 4: VMnet5 / VMnet6 and two new GW01 NICs

- **Goal:** two isolated segments and a GW01 leg in each.
- **Virtual Network Editor:** VMnet5 192.168.60.0/24, VMnet6 192.168.50.0/24, *Host-only*, **host adapter off**,
  **DHCP off**. VMnet1/8 and VMnet2–4 untouched.
- **GW01 (powered off, snapshot `GW01-pre-dmz`, `.vmx` copied to `.vmx.bak2`):** `ethernet4` → VMnet5, `ethernet5` → VMnet6,
  both `virtualDev = "vmxnet3"`.
- **Problems met / lessons (important):**
  1. The GUI added the NICs as **e1000** (`em0/em1`). Fixed in the `.vmx` with VMware fully closed.
  2. After the fix FreeBSD **renumbered all NICs**: the new adapters sit on PCI bridge functions that enumerate
     between the old ones (`pciSlotNumber` 1184/1216 vs 160–256). Result: vmx1 = new DMZ NIC (MAC …d1),
     vmx3 = new ATTACK NIC (…db), old SERVERS moved to vmx2, CLIENTS to vmx4, LAN/management to vmx5 —
     so LAN and SERVERS addresses sat on the wrong wires and SSH to GW01 died.
     **Fix:** console option 1, assign by **MAC**: WAN vmx0 (…a9), LAN vmx5 (…c7), OPT1 SERVERS vmx2 (…b3),
     OPT2 CLIENTS vmx4 (…bd). Rules follow interface identifiers (`lan`, `opt1`…), so they survived.
  3. After reassigning, traffic still failed until **GW01 was rebooted** (probably stale addresses/routes on the old
     devices; not proven). Rule: **reboot after a console reassignment**.
  4. Always predict NIC order from MACs + `pciSlotNumber` before booting, and compare after.
- **Verification:** console banner shows the four interfaces with the right IPs; host SSH to 192.168.90.254 OK;
  SIEM01 pings 192.168.70.254; Splunk web reachable; HTTPS and SSH fingerprints unchanged.
- **Rollback:** revert to snapshot `GW01-pre-dmz`.

## Step 5: GW01 DMZ / ATTACK interfaces and rules

- **Goal:** ADR-0010 in place.
- **Interfaces:** OPT3 → `DMZ` vmx1 192.168.60.254/24; OPT4 → `ATTACK` vmx3 192.168.50.254/24 (static, IPv6 none, no gateway).
- **Config backup first:** *System → Configuration → Backups → Download* to `<LAB_HDD>\SentinelForge\Backups\GW01\` (outside Git).
- **Aliases and rules:** exactly as in ADR-0010. TEMP egress rules created **disabled**.
- **Verification:** `pfctl -sr` (as root on GW01) lists the rules on vmx1/vmx3 with their labels; TEMP rules absent; tables
  `WEB01` and `SIEM01` hold one address each.
- **Lessons:** the OPNsense 26.7 rule editor would not take a free-typed port → port alias `SPLUNK_S2S`;
  enabling a rule does nothing until **Apply**.
- **Rollback:** restore the downloaded `config.xml`.

## Step 6: WEB01

### 6a VM and OS

- VM `<LAB_HDD>\SentinelForge\VMs\WEB01`, Ubuntu 64-bit, 2 vCPU, 3 GB, 40 GB, `.vmx` fixed to `vmxnet3` + `firmware = "efi"`
  (with VMware closed). Installer: 192.168.60.10/24, gateway + DNS 192.168.60.254, search `sf.home.arpa`.
- Mirror access only through **TEMP DMZ egress** (enabled + Apply for the install, disabled afterwards).
- Host route (approved): `route -p add 192.168.60.0 mask 255.255.255.0 192.168.90.254`. No route to ATTACK.
- SSH: key `~/.ssh/sf-web01`, host key ED25519 `SHA256:gEHWkMTmUzTgqxMVZswrUy9b7sJvxCwM2NhTK58z9yo` checked on the
  console (TOFU); `/etc/ssh/sshd_config.d/10-sentinel-forge.conf` = same five settings as SIEM01; password login denied.
- Snapshots: `WEB01-base`, later `WEB01-waf-ready`.

### 6b Docker stack `sfweb` (`/opt/sf-web`)

- Ubuntu packages `docker.io` (29.1.3) + `docker-compose-v2` (2.40.3) — no third-party repository.
  `/etc/docker/daemon.json`: `json-file`, `max-size 10m`, `max-file 3`.
- Services (all images **pinned by digest**):

  | Service | Image (digest prefix) | Network | Published |
  |---|---|---|---|
  | `juiceshop` | `bkimminich/juice-shop@sha256:bf5cb003…` | `app` (internal) | – |
  | `dvwa` | `ghcr.io/digininja/dvwa@sha256:61167ec2…` | `app` | – |
  | `db` | `mariadb@sha256:aed943ea…` | `app` | – |
  | `waf-juice` | `owasp/modsecurity-crs@sha256:f4843123…` (CRS 4.31, ModSecurity 3.0.17) | `edge` + `app` | 80 → 8080 |
  | `waf-dvwa` | same image, self-signed TLS | `edge` + `app` | 443 → 8443 |

- `app` is `internal: true`: the apps have **no egress even when the host has** (proven with a busybox container on
  `sfweb_app`: blocked; on `edge`: open).
- WAF settings: `MODSEC_RULE_ENGINE=DetectionOnly` (step 8/9 switch it via `compose.override.yaml`),
  audit log JSON at `/var/log/modsec/audit.json`, access log at `/var/log/nginx/access.log`, both bind-mounted to
  `/var/log/sf-web/<waf>/{modsec,nginx}/`. The DVWA database root password is in `.env` (mode 600, **not in Git**).
- **Verification:** host listens only on 80/443 (`docker-proxy`); Juice Shop and DVWA load from the host browser;
  a test SQLi string produced CRS 942100 + 949110 in `audit.json`.

### 6c Splunk Universal Forwarder

- Package `splunkforwarder-10.6.2.5-b07ce3b48d58-linux-amd64.deb`, SHA512 matched the vendor `.sha512`; runs as
  `splunkfwd` (in `adm`), systemd `SplunkForwarder.service`.
- App `/opt/splunkforwarder/etc/apps/sf_web_uf/local/`:

  ```ini
  # outputs.conf
  [tcpout]
  defaultGroup = siem01
  [tcpout:siem01]
  server = 192.168.70.10:9997
  useACK = true
  # TLS settings added 2026-12-09: infrastructure/web01/splunkforwarder/sf_web_uf/local/outputs.conf
  ```

  ```ini
  # inputs.conf (paths under /var/log/sf-web/; summarised with wildcards —
  # PENDING: replace with the live file, cat …/sf_web_uf/local/inputs.conf)
  [monitor:///var/log/sf-web/*/modsec/audit.json]
  index = web
  sourcetype = modsec:audit:json
  [monitor:///var/log/sf-web/*/nginx/access.log]
  index = web
  sourcetype = access_combined
  [monitor:///var/log/auth.log]
  index = os
  sourcetype = linux_secure
  [monitor:///var/log/syslog]
  index = os
  sourcetype = syslog
  ```

- SIEM01 app `sf_web_props/local/props.conf` (+ `local.meta` `export = system`):

  ```ini
  [modsec:audit:json]
  SHOULD_LINEMERGE = false
  LINE_BREAKER = ([\r\n]+)
  TRUNCATE = 200000
  KV_MODE = json
  ```

- **Verification:** `index=web | stats count by source sourcetype` shows both WAFs; `index=os` receives auth/syslog;
  GW01 Live View shows 192.168.60.10 → 192.168.70.10:9997 passed by "WEB01 → SIEM01 Splunk UF".

### 6d Time and egress

- After TEMP egress was disabled, WEB01 time sync would have broken (it used a public NTP server through TEMP).
  Fix (approved): ADR-0010 NTP rules + `/etc/systemd/timesyncd.conf.d/10-sf.conf` → `NTP=192.168.60.254`, `FallbackNTP=` (empty).
- **Verification:** `timedatectl timesync-status` → server 192.168.60.254, stratum 2, offset +6 ms;
  `curl -m5 -sS -o /dev/null http://archive.ubuntu.com/ubuntu/ && echo OPEN || echo EGRESS-CLOSED` → `EGRESS-CLOSED`.
- **Lesson:** `cmd | head -1 || echo FAIL` tests the exit code of `head`, not of `cmd`.
- **Open:** evidence of the first `apt full-upgrade` on WEB01 was not captured (PENDING).

## Step 7: KALI01

- **ISO:** `kali-linux-2026.3-installer-amd64.iso`, SHA256 `db9cbed3…b30ec2f`. `SHA256SUMS.gpg` verified on OCI
  `sf-edge01` (independent path) with key **827C 8569 F251 8CC6 77FE CA1A ED65 462E C8D5 E4C5**
  ("Kali Archive Automatic Signing Key 2025") → Good signature; checksum line = host `Get-FileHash`.
- **VM:** `<LAB_HDD>\SentinelForge\VMs\KALI01`, Debian 64-bit, 2 vCPU, 4 GB, 60 GB, VMnet6, `vmxnet3`, UEFI.
  Offline install (no network mirror), 192.168.50.10/24, gateway + DNS .50.254, hostname `kali01`, user `sfadmin`.
  Then `timedatectl set-timezone UTC`, timesyncd `NTP=192.168.50.254`. Snapshot `KALI01-base`.
- **Problem met:** the `.vmx` was edited while VMware Workstation was **open** → VMware rewrote it on close
  (back to `e1000`, `firmware = "bios"`), and the installer then proposed an MBR layout without an ESP.
  Stopped before writing the disk. **Rule:** check `Get-Process vmware*` is empty before editing a `.vmx`, and the
  edit script must **replace** existing `virtualDev` / `firmware` lines, not only append.
- **Verification:** Juice Shop and DVWA → 200; WEB01:22, SIEM01:9997, GW01:443, 1.1.1.1:443 → timeout, each block
  visible in Live View with the expected rule description; NTP synced (offset was +13.6 s before).

## Step 8: Cycle 1 — SQL injection (DVWA) and port scan

### 8a Attack (DetectionOnly)

- DVWA security level **Low**, logged-in session; an automated SQL injection tool (sqlmap) run from KALI01 against
  DVWA's SQL Injection page with that session. With a placeholder instead of the real session cookie it reported
  "not injectable" — the tool needs a valid session.

### 8b Detection

```spl
index=web sourcetype=modsec:audit:json
| spath path=transaction.client_ip output=src_ip
| spath path=transaction.request.headers.User-Agent output=ua
| spath path=transaction.response.http_code output=status
| spath path=transaction.messages{}.details.ruleId output=rule_id
| fillnull value="-" src_ip ua status
| stats count dc(rule_id) AS rule_count values(rule_id) AS rule_ids values(status) AS status by src_ip ua
| sort - count
```

- Result: 192.168.50.10, 398 events, **28 CRS rules**, status 200/302 → fully seen, nothing blocked.
- **Lessons:** `stats … by a b` drops rows where a by-field is null → `fillnull` first. Header names in the audit JSON
  keep the client's spelling (`User-Agent`, `user-agent`, `User-agent`), so a single path misses some; use
  `coalesce()` over the variants. External clients keep their real IP behind Docker; requests made **on WEB01 to its own
  IP** show as 192.168.60.10, and the earlier tests from inside the host as the bridge gateway 172.18.0.1.

### 8c Block

`/opt/sf-web/compose.override.yaml` (Compose merges it automatically; the main file stays untouched):

```yaml
services:
  waf-dvwa:
    environment:
      MODSEC_RULE_ENGINE: "On"
```

`docker compose up -d waf-dvwa` → `MODSEC_RULE_ENGINE=On`. From KALI01: test SQLi string → **403**, `login.php` → **200**.
Rollback: delete the override, `docker compose up -d waf-dvwa`.

### 8d Alert SF-WEB-001

Saved search in [detection/splunk/SF-WEB-001-sqli-per-source.spl](../../detection/splunk/SF-WEB-001-sqli-per-source.spl).
Settings (used for all three alerts): Scheduled, cron `*/5 * * * *`, time range `-6m@m` → `-1m@m`,
trigger *Number of results > 0*, **For each result**, throttle on `src_ip` for 30 min, action *Add to Triggered Alerts*,
severity High. Six test requests (all 403) → alert fired **14:45 UTC**.

- **Lessons:** the `-1m@m` end leaves room for indexing delay. In the dark Splunk UI the **darker** toggle button is the selected one.

### 8e Port scan → SF-NET-001

From KALI01: `sudo nmap -sS -Pn -p 1-1000 192.168.60.10` → 80/443 open, 998 filtered (dropped by ADR-0010 ATTACK rule 7).
Detection in [SF-NET-001](../../detection/splunk/SF-NET-001-port-scan-from-lab.spl): distinct blocked destination
ports per source → ≥ 20. First scan: 659 ports in 6 s, interface vmx3. Alert fired **16:25 UTC**.

- **Log-loss check:** a lower-than-expected count looked like log loss. Measured at each hop for the day:
  GW01 `/var/log/filter/filter_<date>.log` = **1,677** block lines = Splunk **1,677** events → the syslog + Splunk
  path is lossless; the first low number was **indexing delay** at search time. Per scan only 555–874 of 998 ports
  appear (988 over all scans); this gap is before GW01's disk (pflog or nmap behaviour) — open, does not affect the
  threshold.
- **Lesson:** `grep` on `filterlog.log` printed "binary file matches" and counted 0 → use `grep -a`.

## Step 9: Cycle 2 — XSS (Juice Shop) with false-positive tuning

### 9a–9b Attack and baseline (DetectionOnly)

- Juice Shop's browser search (`/#/search?q=`) never reaches the server (fragment); the server-side endpoint is
  `/rest/products/search?q=`. A test script tag there → CRS **941100, 941110, 941160, 941390** + 949110, status 200.
- Baseline from normal browsing (host 192.168.90.1): 920350 (numeric Host, ×65) and **one request with 920420 + 949110**.

### 9b-2 False positive

The request was Juice Shop's own `POST /socket.io/?EIO=4&transport=polling` with `Content-Type: text/plain;charset=UTF-8`.
CRS 4.31's allowed content types do not include `text/plain` → 920420 (5) + 920350 (3) = 8 ≥ 5 → in `On` mode the app's
live notifications would have received 403.

### 9b-3 Tuning (still DetectionOnly)

File [infrastructure/web01/waf-juice/REQUEST-900-EXCLUSION-RULES-BEFORE-CRS.conf](../../infrastructure/web01/waf-juice/REQUEST-900-EXCLUSION-RULES-BEFORE-CRS.conf),
mounted read-only into `waf-juice` via the override:

```text
SecAction "id:1000,phase:1,pass,nolog,ctl:ruleRemoveById=920350"
SecRule REQUEST_FILENAME "@beginsWith /socket.io/" "id:1001,phase:1,pass,nolog,ctl:ruleRemoveById=920420"
```

- **Principle:** the narrowest possible exception — remove 920420 only on `/socket.io/`, not allow `text/plain` everywhere.
- **Verification (three directions):** the XSS request still matched 941xxx (now without 920350 → regression OK);
  `POST /socket.io/` with `text/plain` → no rule; the same POST to `/rest/sf-test` → 920420 + 949110 (exception is narrow).
- **Problem met:** `nginx -t` right after `docker compose up -d` failed with `unknown directive "HTTP3_CONFIG"`. The
  entrypoint script `96-update-http3-config.sh` had not yet replaced the placeholder. Positive control on `waf-dvwa`
  passed; re-run on `waf-juice` once **healthy** passed. **Rule:** run config checks after the container is healthy.

### 9c–9d Block and false-positive check

Override adds `MODSEC_RULE_ENGINE: "On"` to `waf-juice` (backup `compose.override.yaml.bak2`). KALI01: XSS → **403**,
`?q=apple` → **200**. Normal browsing after the switch: 65 requests in the first full minute, all 200/304, **no 403**
(`timechart span=1m count by status`).

### 9e Alert SF-WEB-002

[SF-WEB-002](../../detection/splunk/SF-WEB-002-xss-per-source.spl) fired **17:20 UTC** (14 hits, 5 rules, all 403).
**Problem met:** the alert was first saved with the wrong search (the step 9d check with an inline `earliest=-10m`)
and never fired. **Rule:** no inline `earliest`/`latest` in alert SPL — the alert's own time range must govern.

## Lessons summary (for future phases)

1. Adding NICs to a VMware FreeBSD VM can renumber every interface — map by MAC, reassign on the console, reboot.
2. Edit a `.vmx` only with VMware closed; scripts replace lines rather than append.
3. Firewall: pass rules to the gateway itself go above the RFC1918 block; nothing works until **Apply**.
4. Splunk: explicit `inputs.conf` sourcetype beats `props [source::]`; search-time knowledge needs `export = system`;
   `stats by` drops nulls; allow for indexing delay before calling something "lost".
5. WAF: tune in DetectionOnly against a **baseline of legitimate traffic** before switching to `On`; prove both that
   attacks are still detected (regression) and that normal use gets no 403.
6. Count at every hop (source disk → SIEM) before concluding where data goes missing.
7. Transport hardening lessons (negative tests for authentication, parallel cut-over): see the
   [SIEM01 transport hardening runbook](SF-04-siem01-transport-hardening.md).
