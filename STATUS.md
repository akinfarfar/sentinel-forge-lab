# Status

_Last updated: 2026-12-23 10:00 (UTC). Current phase: **SF-03 SIEM — WAZUH01 manager with four agents; first Windows endpoint WS01 (UF + Sysmon) live with five Windows detections; SF-04 Phase A done, Phase B (public decoy) not started**._

## Phase overview

| Phase | State |
|---|---|
| SF-00 Foundation | **DONE** (2026-12-04) |
| SF-01 Cloud edge (OCI) | **DONE** (2026-12-06) — network, instance, OS baseline, €0 cost check VERIFIED; follow-ups below |
| SF-02 VMware lab network | **Core done** — networks, GW01 OPNsense, segment firewall policy live-tested (2026-12-06); follow-ups below (spoof test, reboot persistence, GW01 hardening) |
| SF-03 SIEM | **In progress** — Splunk 10.6.2.5 VERIFIED (2026-12-06); indexes, TCP 9997 receiving, GW01 syslog → index `network` VERIFIED (2026-12-07); host firewall + mutual TLS on 9997 and syslog 6514 VERIFIED (2026-12-09, ADR-0011); WAZUH01 manager → Splunk with agents SIEM01, WEB01, GW01 VERIFIED (2026-12-13, ADR-0012); sf-edge01 via WireGuard VERIFIED (2026-12-14, ADR-0014); silence alert SF-WAZUH-001 + edge CIS 76 % (2026-12-14, ADR-0015); WS01 Windows UF + Sysmon → `wineventlog` VERIFIED (2026-12-15, ADR-0016); Windows detections SF-WIN-001 … 004 live and positive-tested (2026-12-16); clock-ahead blind spot closed + SF-WIN-005 (2026-12-20) |
| SF-04 Web attack-and-defense lab | **Phase A done** (2026-12-08) — DMZ + ATTACK segments, WEB01 WAF stack, KALI01, two purple-team cycles, three detections; Phase B (public decoy) needs domain details + approval |
| SF-05 … SF-11 | Not started |

## VERIFIED (with evidence)

| Date | Item | Evidence |
|---|---|---|
| 2026-12-04 | Host baseline: OS, VMware version, CPU, RAM, GPU, disks, hypervisor/VBS state, networks, tools | host baseline (kept private) |
| 2026-12-04 | No CIDR overlap between existing host networks and planned 192.168.70/80/90.0/24 or OCI 10.70.0.0/16 | same document, "Networks" |
| 2026-12-04 | Fast Startup and hibernation are off | same document |
| 2026-12-04 | Host housekeeping: system drive freed to ~138.9 GiB, old temp data archived to the HDD, DISM StartComponentCleanup run | same document, "Housekeeping" |
| 2026-12-04 | Repository skeleton committed and pushed; GitHub repository visibility **Private** | `git log`, `gh repo view` |
| 2026-12-04 | Dedicated ED25519 SSH key for the cloud edge | [SF-01 runbook](docs/runbooks/SF-01-oci-edge.md), step 8 |
| 2026-12-05 | OCI account checks; leftover VCN `SOC-TPot-Lab` deleted; budget €1 with 10% alert | SF-01 runbook, steps 1–3 |
| 2026-12-05 | `sf-vcn` 10.70.0.0/16, `sf-igw`, hardened default SL, subnet `sf-public`, NSG `sf-nsg-ssh` (SSH from home /32 only) | SF-01 runbook, steps 4–7 |
| 2026-12-05 | `sf-edge01` A1.Flex 1 OCPU / 4 GB, Ubuntu 24.04.5 aarch64, 80 GB; SSH login, host key fingerprint matched | SF-01 runbook, steps 9–10 |
| 2026-12-05 | OS baseline: full-upgrade + reboot (kernel 7.0.0-1020-oracle), unattended-upgrades, UTC/NTP, sshd hardening (root login denied in live test) | SF-01 runbook, step 11 |
| 2026-12-06 | SF-01 docs committed and pushed (`ba6bb3d`) | `git log --oneline origin/main` |
| 2026-12-06 | OCI Cost Analysis 2026-12-01 … 12-05: **€0.00** for all services, incl. Compute and Block Storage | `evidence/SF-01/` item 16 |
| 2026-12-06 | VMware network config location (64-bit registry `VMnetLib\VMnetConfig`), `vmnetdhcp.conf`, VMnetDHCP + NAT services running | [SF-02 runbook](docs/runbooks/SF-02-vmware-lab-network.md), step 1 |
| 2026-12-06 | VMnet1 / VMnet8 host adapters repaired: 192.168.23.1/24 and 192.168.124.1/24 (were APIPA only) | SF-02 runbook, steps 2–4 |
| 2026-12-06 | VMnet2 192.168.70.0/24, VMnet3 192.168.80.0/24 (host-only, no host adapter, DHCP off); VMnet4 192.168.90.0/24 (host adapter 192.168.90.1, DHCP off) | SF-02 runbook, step 5 |
| 2026-12-06 | SF-02 network docs committed and pushed (`bc94a3f`) | `git log --oneline origin/main` |
| 2026-12-06 | OPNsense 26.7 dvd image SHA256 matched mirror checksum file and release announcement (two sources; no signature check) | [SF-02 GW01 runbook](docs/runbooks/SF-02-gw01-opnsense.md), step 1 |
| 2026-12-06 | GW01 VM: HDD, 2 vCPU, 3072 MB, 20 GB, UEFI, 4 × vmxnet3; NIC order proven by MAC (vmx0 WAN … vmx3 management) | GW01 runbook, steps 2–4 |
| 2026-12-06 | GW01 installed (ZFS stripe); WAN DHCP 192.168.124.130/24 via 192.168.124.2; LAN (management) 192.168.90.254/24; host reaches TCP 443 from 192.168.90.1 | GW01 runbook, steps 5–6 |
| 2026-12-06 | Web GUI certificate fingerprint matched console (SHA256 69ebd358…5e8628) | GW01 runbook, step 6 |
| 2026-12-06 | Wizard: gw01.sf.home.arpa, UTC, Unbound + DNSSEC, WAN blocks RFC1918 + bogons, LAN DHCP off | GW01 runbook, step 7 |
| 2026-12-06 | Snapshot `GW01-26.7-fresh-install`, then update to OPNsense 26.7.10p2 / FreeBSD 15.1-RELEASE-p7 / OpenSSL 3.5.10, "up to date" | GW01 runbook, step 8 |
| 2026-12-06 | WAN IPv6 None: only gateway `WAN_DHCP` remains | GW01 runbook, step 9 |
| 2026-12-06 | SSH: `sfadmin` key-only, root off, password off, listen 192.168.90.254 only (`sshd -T`); host key ED25519 SHA256:b/7C4P…6UEWA verified via console | GW01 runbook, step 10 |
| 2026-12-06 | OPT1 `SERVERS` 192.168.70.254/24, OPT2 `CLIENTS` 192.168.80.254/24 (static, IPv6 none, no gateway) | GW01 runbook, step 11 |
| 2026-12-06 | Segment firewall policy (group `LAB_SEG`, aliases `RFC1918`, `GW_MGMT_PORTS`, 5 rules) loaded — compiled rules checked with `pfctl -sr` | GW01 runbook, step 12; ADR-0006 |
| 2026-12-06 | GW01 docs committed and pushed (`78fab16`) | `git log --oneline origin/main` |
| 2026-12-06 | Ubuntu 24.04.5 server ISO: `SHA256SUMS` GPG signature good (key 8439 38DF … EFE2 1092), checked on sf-edge01 (independent path); ISO hash matches | [SF-03 runbook](docs/runbooks/SF-03-siem01-splunk.md), step 1 |
| 2026-12-06 | SIEM01 VM: SSD, 4 vCPU, 8 GB, 80 GB, UEFI, vmxnet3 on VMnet2; Ubuntu 24.04.5, 192.168.70.10/24 via GW01 | SF-03 runbook, steps 2–4 |
| 2026-12-06 | Host persistent routes 192.168.70.0/24 and 192.168.80.0/24 via 192.168.90.254; SSH to SIEM01 from 192.168.90.1 | SF-03 runbook, step 5 |
| 2026-12-06 | SIEM01 SSH: key only, root off, host key ED25519 SHA256:N1BP9I…P+QGbxMoqrxs verified via console; password login denied in negative test | SF-03 runbook, step 6 |
| 2026-12-06 | Snapshot `SIEM01-base-install`; full-upgrade (36 pkgs) + reboot: 0 failed units, 0 upgradable | SF-03 runbook, step 7 |
| 2026-12-06 | **ADR-0006 live test**: rules 1–5 behave as written from SERVERS; blocks logged in Live View with rule descriptions | SF-03 runbook, step 8; GW01 runbook, step 13 |
| 2026-12-06 | DNS incident: upstream UDP/53 interception proven (TEST-NET-1 answered over UDP; DNSSEC stripped); fix: Unbound DoT to Quad9, DNSSEC kept; only TCP/853 on WAN | [ADR-0008](docs/adr/ADR-0008-gw01-dns-over-tls.md) |
| 2026-12-06 | Splunk 10.6.2.5 package SHA512 matches vendor value; snapshot `SIEM01-pre-splunk`; installed as user `splunk`, `Splunkd.service` systemd-managed, enabled + active | SF-03 runbook, steps 10–11 |
| 2026-12-06 | Splunk Developer Personal License: Enterprise group, 10,240 MB/day, valid until 2027-06-04 | SF-03 runbook, step 12; ADR-0007 |
| 2026-12-06 | Splunk Web HTTPS only; certificate SHA256 3B:BF:FE:7D…0F:19:B1:10 matched console vs browser; HTTP refused | SF-03 runbook, step 13 |
| 2026-12-08 | GW01 `config.xml` backups exist outside Git (2026-12-06 18:03 UTC, before the DoT change; 2026-12-07 13:22 UTC, before the DMZ/ATTACK rules) | [evidence/SF-04](evidence/SF-04/README.md) item 8 |
| 2026-12-07 | Splunk indexes `web`/`network`/`os` (90 days, size caps) and TCP 9997 receiving, as `sf_*` apps | [SF-04 runbook](docs/runbooks/SF-04-web-dmz-lab.md), step 1 |
| 2026-12-07 | GW01 → SIEM01 syslog TCP 5514 (rsyslog, per-sender files) → index `network`; filterlog fields extracted | SF-04 runbook, steps 2–3 |
| 2026-12-07 | VMnet5 `DMZ` 192.168.60.0/24, VMnet6 `ATTACK` 192.168.50.0/24; GW01 NIC renumbering found and fixed (reassign by MAC + reboot) | SF-04 runbook, step 4 |
| 2026-12-07 | GW01 OPT3 `DMZ` .60.254, OPT4 `ATTACK` .50.254; ADR-0010 rules compiled (`pfctl -sr`) | SF-04 runbook, step 5; ADR-0010 |
| 2026-12-08 | WEB01 (Ubuntu 24.04.5, .60.10): SSH hardened, Docker stack with digest-pinned images, apps on internal network without egress, host egress closed, NTP via GW01 | SF-04 runbook, step 6 |
| 2026-12-08 | Splunk UF 10.6.2.5 on WEB01 (SHA512 matched) → SIEM01:9997, WAF audit + access logs in `web`, auth/syslog in `os` | SF-04 runbook, step 6c |
| 2026-12-08 | Kali 2026.3 ISO GPG-verified on sf-edge01; KALI01 (.50.10) reaches only WEB01 80/443; other targets blocked and logged | SF-04 runbook, step 7; ADR-0010 |
| 2026-12-08 | Cycle 1: SQLi on DVWA seen in DetectionOnly (28 CRS rules) → `waf-dvwa` On → 403; alert SF-WEB-001 fired | SF-04 runbook, step 8 |
| 2026-12-08 | Port scan from KALI01 → alert SF-NET-001 fired; GW01 log count = Splunk count (1,677), no loss in the syslog path | SF-04 runbook, step 8e |
| 2026-12-08 | Cycle 2: XSS on Juice Shop; false positive (socket.io, 920420) tuned narrowly; `waf-juice` On → 403, no 403 in normal use; alert SF-WEB-002 fired | SF-04 runbook, step 9; [detection/](detection/README.md) |
| 2026-12-09 | SIEM01 host firewall (ufw): default deny in; 22/8000 from mgmt, 9997 from WEB01, syslog from GW01 only; blocks logged; existing flows kept | [SIEM01 transport hardening](docs/runbooks/SF-04-siem01-transport-hardening.md), step 1 |
| 2026-12-09 | Lab CA `SF Lab Root CA` (SHA256 E3:65:FE:3A…6F:8C:09, to 2036); per-service certificates, client keys generated on the client (CSR) | same runbook, steps 2 and 4 |
| 2026-12-09 | WEB01 UF → SIEM01 9997 mutual TLS; plaintext, no-certificate and wrong-CN connections rejected; no data loss (lag peak 350 s, drained) | same runbook, step 3; [ADR-0011](docs/adr/ADR-0011-authenticated-log-transport.md) |
| 2026-12-09 | GW01 config backup after the DMZ/ATTACK rules (`…20261209111423.xml`, outside Git) | [evidence/SF-04](evidence/SF-04/README.md) item 8 |
| 2026-12-09 | GW01 → SIEM01 syslog over TLS 6514 (client cert `gw01-syslog`, server SAN IP); plaintext 5514 removed; no empty minute in Splunk across five restarts | same runbook, steps 5 and 7 |
| 2026-12-11 | Splunk Web uses a certificate from the name-constrained `SF Lab Web CA` (constraint proven: `example.com` rejected); Windows (admin user) trusts only that CA; browser without warning, fingerprint matched | [SIEM01 transport hardening](docs/runbooks/SF-04-siem01-transport-hardening.md), step 8 |
| 2026-12-11 | Splunk 10 PostgreSQL sidecar on 0.0.0.0:5432: listen address hard-coded; disabling it breaks the KV store (test + rollback); **accepted** with ufw + `pg_hba` reject-all-remote | [SIEM01 transport hardening](docs/runbooks/SF-04-siem01-transport-hardening.md), step 9 |
| 2026-12-11 | Both CA private keys offline on a BitLocker USB drive (hashes matched, restore drill passed), originals on SIEM01 shredded; services unaffected; duplicate service-key copies in `~/sf-pki` shredded after public-key match with the deployed keys | [SIEM01 transport hardening](docs/runbooks/SF-04-siem01-transport-hardening.md), step 10; ADR-0011 |
| 2026-12-09 | **Finding:** rsyslog 8.2312 `ossl` driver accepted a lab-CA certificate with the wrong CN (`permittedPeer` not enforced); switched to `gtls` → rejected; `rsyslog-openssl` removed | same runbook, step 6; ADR-0011 |
| 2026-12-12 | WAZUH01 VM (HDD, 2 vCPU, 4 GB, 50 GB, UEFI, vmxnet3 VMnet2), Ubuntu 24.04.5 at 192.168.70.20; SSH key only, host key verified on console; snapshots `WAZUH01-base-install`, `WAZUH01-updated` | [SF-03 WAZUH01 runbook](docs/runbooks/SF-03-wazuh01-manager.md), steps 1–2 |
| 2026-12-12 | Interrupted upgrade (dpkg half-configured, RCU stalls) repaired on console; `dpkg --audit` exit-code pitfall recorded | same runbook, step 2 |
| 2026-12-12 | Wazuh repo key fingerprint `0DCF CA55 … 2911 1145` equal over two paths; `wazuh-manager` 4.14.11-1 held; ufw: 1514/1515 per agent only, API 55000 closed | same runbook, step 3; [ADR-0012](docs/adr/ADR-0012-wazuh-manager-only-to-splunk.md) |
| 2026-12-13 | First signing with the **offline** lab CA (`wazuh01-uf`, serial `3AB7232D…35B628F9`); `.srl` on USB = SIEM01 | same runbook, step 4 |
| 2026-12-13 | WAZUH01 UF → SIEM01 9997 mTLS → index `wazuh` (JSON, timestamp parsed) | same runbook, step 4; [evidence/SF-03/WAZUH01.md](evidence/SF-03/WAZUH01.md) |
| 2026-12-13 | Enrollment with password (rotated after exposure); agents `001 siem01`, `002 web01` Active; SSH failures → rule 5710 in Splunk for both | same runbook, step 5 |
| 2026-12-13 | GW01 DMZ exception WEB01 → WAZUH01 TCP 1514/1515 (logged, above block rules); empty-alias finding (`Loaded# 0`) fixed | same runbook, step 5; ADR-0012 |
| 2026-12-13 | WAZUH01 and SIEM01 clocks within ±10 ms of NTP | same runbook, step 6 |
| 2026-12-13 | GW01 updated to OPNsense 26.7.11p1 (FreeBSD 15.1-RELEASE-p8); rules and log flows intact after reboot | same runbook, step 7 |
| 2026-12-13 | GW01 `os-wazuh-agent` → agent 003 Active, manager command paths off; plugin sshd filter gap fixed (extra syslog-ng file), SSH failures → 5710 in Splunk; rootcheck rule 100100 loaded | same runbook, step 7 |
| 2026-12-14 | WireGuard GW01 ↔ sf-edge01 (10.200.0.0/30, GW01 initiates, OCI NSG UDP 51820 from home /32, edge AllowedIPs WAZUH01 only); agent 004 `sf-edge01` Active; SSH failures → 5710 | same runbook, step 8; [ADR-0014](docs/adr/ADR-0014-wireguard-gw01-edge-tunnel.md) |
| 2026-12-14 | Incident: manager start timed out at boot (down 09:44–12:11 UTC); fixed with `TimeoutStartSec=300` | same runbook, step 9 |
| 2026-12-14 | Rule 100100 confirmed on a real GW01 rootcheck scan with the manager up (only 503/506, no 510) | same runbook, step 10 |
| 2026-12-14 | Splunk alert SF-WAZUH-001 "Wazuh index silent" live; positive test fired in Triggered Alerts | same runbook, step 11; [detection/](detection/README.md) |
| 2026-12-14 | sf-edge01 reboot: tunnel, agent and iptables persistent; CIS SCA 50 → 76 % (batches 1–3: sysctl, sshd, PAM, AppArmor/auditd boot params, 53 audit rules locked); 63 remaining failures documented as exceptions | same runbook, step 12; [ADR-0015](docs/adr/ADR-0015-edge-cis-baseline-and-exceptions.md) |
| 2026-12-15 | WS01 (Windows 11 Enterprise Eval 26H2) on CLIENTS 192.168.80.10, UEFI + Secure Boot + vTPM; failed installs root-caused to NVMe write latency on the shared HDD (fixed with SATA disk) | [SF-03 WS01 runbook](docs/runbooks/SF-03-ws01-windows-uf.md), steps 1–3 |
| 2026-12-15 | GW01 LAB_SEG rule WS01 → SIEM01 9997 (above RFC1918 block) + SIEM01 ufw; Live View pass entries | same runbook, steps 4 and 12 |
| 2026-12-15 | Splunk UF 10.6.2.5 on WS01 (SHA512 + Authenticode), cert `ws01-uf` from the offline lab CA, mTLS + ACK to SIEM01; index `wineventlog` | same runbook, steps 5–8; [ADR-0016](docs/adr/ADR-0016-windows-endpoint-telemetry.md) |
| 2026-12-15 | Audit policy (4688 with command line, logon, account/group mgmt), 4104 script block logging, in-box Sysmon (SwiftOnSecurity config) → EID 1/3/8/11/22 in Splunk | same runbook, steps 10–11 |
| 2026-12-15 | UF management port off; reboot keeps time zone, services and connection; snapshot `WS01-base-install` | same runbook, step 12 |
| 2026-12-16 | WS01 follow-up: `inputs.conf` = Git; no orphan disk; w32time poll 900 s (was 8.4 s behind after cold boot, auto-sync proven incl. after a cold boot: boot 11:54:31, first sync 12:12:30, +0.75 s); EID 8 / 4688 noise classified (no ingestion filter); UF 30 s reconnect also on WEB01 | same runbook, step 13 |
| 2026-12-16 | Windows detections live, each positive-tested with a benign trigger: SF-WIN-001 local Administrators add (fired 12:35:01), SF-WIN-002 sensor silent with boot guard (13:05:01; UF backlog delivered, no loss), SF-WIN-003 encoded PowerShell (13:25:00; no hits in 7 days besides tests), SF-WIN-004 discovery burst (18:30:01) | [detection/](detection/README.md); [evidence SF-03/WS01](evidence/SF-03/WS01.md) X30–X37 |
| 2026-12-16 | SF-WAZUH-001 trigger 10:30:03 explained: splunkd started 10:29 (lab power-on), not a Wazuh outage | evidence SF-03/WS01 X32 |
| 2026-12-16 | Detection hardening: boot guard on SF-WAZUH-001 (10:30 trigger was a SIEM01-start artifact); SF-WIN-001/003/004 select by index time (`-24h` range + `_index_*` window) — old logic proven to miss a late 4732 (lag 680 s), new logic fired 19:15:00 on the same test; `user` column without `NOT_TRANSLATED`; live = Git checked via `rest` | [detection/](detection/README.md); evidence SF-03/WS01 X38–X41 |
| 2026-12-20 | Clock-ahead blind spot: WS01 +2 h test proved SF-WIN-001 missed a future-stamped 4732 with `latest=now`; SF-WIN-001/003/004 now `-24h` → `+1d`; new SF-WIN-005 (event timestamps > 5 min ahead of index time, 4 indexes, 7-day baseline clean); repeat test fired both SF-WIN-001 15:10:00 and SF-WIN-005 15:10:01; live = Git via `rest` | [detection/](detection/README.md); evidence SF-03/WS01 X42–X45; [case SF-IR-002](docs/cases/SF-IR-002-ws01-detection-validation.md) |
| 2026-12-20 | Two investigation reports (lab): SF-IR-001 web/DMZ attack simulation 2026-12-08 (detection gaps, detection-only WAF, no alert notifications, WEB01 egress traced to Ubuntu call-home services by live capture) and SF-IR-002 WS01 detection validation | [docs/cases/](docs/cases/README.md) |
| 2026-12-20 | WEB01 call-home traffic removed (motd-news, fwupd, apt-news, then `snapd`, which the hourly Wazuh syscollector scan kept waking); new SF-NET-002 blocked egress from DMZ (index time, internet/private split, 7-day baseline 0), test 18:36:38 → fired 18:40:01 with 2 results; live = Git via `rest` | [detection/](detection/README.md); evidence SF-04 items 54–59; [case SF-IR-001](docs/cases/SF-IR-001-web-dmz-attack.md) |
| 2026-12-20 | Security check-up of the lab (sample engagement): read-only host scripts, GW01 ruleset read, scans from ATTACK, DMZ lateral test, OCI NSG read; 13 findings + 3 notes, every one cross-checked by two sources | Check-up report (Turkish, outside Git) |
| 2026-12-20 | WAZUH01 API: default credentials for `wazuh` and `wazuh-wui` worked (HTTP 200) → both rotated, `api.yaml` `host: ['127.0.0.1']`; defaults 401, LAN refused, 4 agents Active | Check-up finding B1 |
| 2026-12-20 | GW01 updated 26.7.11p1 → 26.7.11p3 (firmware screen "no updates available") | Check-up finding B4 |
| 2026-12-21 | SIEM01: retired key `SHA256:y2K8W305…` removed from `authorized_keys` (line had a CRLF ending, first `sed` matched nothing); old key now refused, new key works | Check-up finding B9 |
| 2026-12-21 | New health rule SF-OPS-001 host log source silent (lookup of expected sources, thresholds from gap analysis); live test: WEB01 UF stopped → alert after 17 min | [detection/](detection/README.md); finding B2 |
| 2026-12-21 | WEB01 patch window 16:27–16:43 UTC: snapshot `WEB01-pre-b3-patch`, TEMP DMZ egress on → 60 security updates (libc6, dbus, perl, gpg, krb5, python3.12 …) → off, reboot; GW01 log block → pass → block | Check-up finding B3 |
| 2026-12-22 | CLIENTS as a guest-network stand-in: Dnsmasq DHCP (.100–.150, WS01 reserved .10) and a logged egress rule; Splunk joins MAC, internal IP and destination | [H3 runbook](docs/runbooks/H3-access-log-archive.md), step 1 |
| 2026-12-22 | Daily access log archive on SIEM01: SHA-256 manifest chain, RFC 3161 timestamp, immutable files; tamper test in a separate folder; SF-5651-001 fired for a deleted newest day | H3 runbook, steps 2, 4, 5 |
| 2026-12-22 | OCI bucket `sf-5651-archive` with a 2-year retention rule (not locked) and a write-only URL: overwrite 403, read 404, admin delete blocked | H3 runbook, steps 3 and 5 |
| 2026-12-23 | First real day (2026-12-22, 311 lines) sealed and copied by the timer; restored and verified on the host from bucket files only | H3 runbook, step 6; [evidence/H3](evidence/H3/README.md) |

## DECIDED (ADRs)

| ADR | Title | Status |
|---|---|---|
| [ADR-0001](docs/adr/ADR-0001-vm-disk-placement.md) | VM disk placement across SSD and HDD | Accepted 2026-12-04 |
| [ADR-0002](docs/adr/ADR-0002-keep-hyperv-vbs.md) | Keep Hyper-V / VBS enabled alongside VMware | Accepted 2026-12-04 |
| [ADR-0003](docs/adr/ADR-0003-a1-no-shielded-instance.md) | Run the OCI A1 cloud edge without Shielded Instance | Accepted 2026-12-05 |
| [ADR-0004](docs/adr/ADR-0004-lab-network-segmentation.md) | Segment the VMware lab into host-only networks routed by GW01 | Accepted 2026-12-06 |
| [ADR-0005](docs/adr/ADR-0005-gw01-opnsense.md) | Use OPNsense for the lab gateway GW01 | Accepted 2026-12-06 |
| [ADR-0006](docs/adr/ADR-0006-lab-segment-firewall-policy.md) | Firewall policy for the lab segments (SERVERS, CLIENTS) | Accepted 2026-12-06 |
| [ADR-0007](docs/adr/ADR-0007-splunk-centric-siem.md) | Splunk Enterprise as the central SIEM; Wazuh as a feeder | Accepted 2026-12-06 |
| [ADR-0008](docs/adr/ADR-0008-gw01-dns-over-tls.md) | GW01 resolves DNS over TLS (Quad9) because upstream UDP/53 is intercepted | Accepted 2026-12-06 |
| [ADR-0009](docs/adr/ADR-0009-web-attack-defense-layer.md) | Web attack-and-defense layer (internal DMZ first, public decoy edge second) | Accepted 2026-12-07 |
| [ADR-0010](docs/adr/ADR-0010-dmz-attack-firewall-policy.md) | Firewall policy for the DMZ and ATTACK segments | Accepted 2026-12-07 |
| [ADR-0011](docs/adr/ADR-0011-authenticated-log-transport.md) | Mutually authenticated TLS for all log transport into SIEM01 | Accepted 2026-12-09 |
| [ADR-0012](docs/adr/ADR-0012-wazuh-manager-only-to-splunk.md) | Wazuh manager only on WAZUH01, alerts to Splunk over the existing mTLS pipeline | Accepted 2026-12-13 |
| [ADR-0014](docs/adr/ADR-0014-wireguard-gw01-edge-tunnel.md) | WireGuard tunnel GW01 ↔ sf-edge01 for cloud-to-lab telemetry (ADR-0013 reserved for the IoT draft) | Accepted 2026-12-14 |
| [ADR-0015](docs/adr/ADR-0015-edge-cis-baseline-and-exceptions.md) | CIS baseline for the cloud edge sf-edge01 and its documented exceptions | Accepted 2026-12-14 |
| [ADR-0016](docs/adr/ADR-0016-windows-endpoint-telemetry.md) | Windows endpoint telemetry from WS01 (UF, in-box Sysmon, classic event format) | Accepted 2026-12-15 |
| [ADR-0017](docs/adr/ADR-0017-tamper-evident-access-log-archive.md) | Tamper-evident archive for client access logs (5651 demo) | Accepted 2026-12-22 |

## PLANNED

| Item | Notes |
|---|---|
| Restrict lab internet egress (rule 5) to 80/443 (+ NTP if needed) | ADR-0006 |
| CLIENTS → SERVERS rules for AD (narrow ports) when DC01 exists | ADR-0006 |
| Patch window procedure for DMZ/ATTACK (TEMP rule on → Apply → update → off → Apply) as a runbook | ADR-0010 |
| More purple-team cycles (e.g. brute force, path traversal, command injection) with one detection each | ADR-0009 |
| Phase B public decoy on sf-edge01 (subdomain, Let's Encrypt, NSG 80/443, WireGuard to GW01) | ADR-0009 — separate approval |
| Universal Forwarder on DC01 (WS01 done 2026-12-15) | ADR-0007, ADR-0016 |
| Wazuh repo GPG key expires 2027-05-15: fetch new key, re-check fingerprint (reminder 2027-05-01) | ADR-0012 |
| Wazuh upgrades: manager first, agents after; all packages held | ADR-0012 |
| Optional: agent-side manager CA verification for enrollment | ADR-0012 |
| Renew Splunk Web certificate before 2028-01-12 (reminder 2027-12-12); lab leaf certificates before 2028-12-08 (reminder 2028-11-08); Web CA to 2031-12-10, Root CA to 2036-12-06 | ADR-0011 |
| CA rotation (new root, re-issue all leaf certificates) at the 2028 renewal or on suspected key compromise; CRL rejected 2026-12-11 (Splunk enforces CRLs only in FIPS mode) | ADR-0011 addendum |
| Same mTLS pattern for new log sources; WAZUH01 done 2026-12-13, WS01 2026-12-15 | ADR-0011 |
| Block lab DNS bypass: egress 53/853 only from GW01 | ADR-0008 |
| Splunk license renewal reminder 2027-05-25 | ADR-0007 |
| DHCP for clients from GW01 or DC01; static addresses for servers | ADR-0004 |

## PENDING (not done — needs evidence, decision or approval)

| Item | Blocked on |
|---|---|
| H3: renew the bucket URL `siem01-write` (expires 2027-12-12) | Calendar, 2027-12-01 |
| H3: lock the 2-year retention rule (irreversible) | Decision |
| VMware networks survive a host reboot (SF-02 step 6) | Next restart + command output |
| Anti-spoofing test + per-segment egress split (rule 5 uses both subnets; anti-spoof rules not `quick`) | A VM on CLIENTS |
| Re-confirm GW01 WAN IPv6 = None (runbook step 9 vs open item during DNS incident) | Screenshot *Interfaces → WAN* |
| WSL broken: Ubuntu distro disk missing — `wsl --unregister Ubuntu` and reinstall | Approval (deletes the distro registration) |
| Git-for-Windows `gpg` fails (`keyboxd`) — GPG checks done on sf-edge01 meanwhile | Fix or keep workaround |
| SF-03 evidence files (items 1–20) saved and sanitized | Owner |
| Delete snapshots `SIEM01-base-install`, `SIEM01-pre-splunk` when SIEM01 is stable | Stability check |
| GW01 web GUI certificate and SSH host key still CN `OPNsense.internal` — regenerate, record new fingerprints | Next step |
| Delete snapshot `GW01-26.7-fresh-install` after GW01 is stable | Stability check |
| VMware Monitor Mode measurement (`vmware.log`) for ADR-0002 | GW01 `vmware.log` line |
| SF-01 / SF-02 evidence files (incl. GW01 items 8–21) saved and sanitized | Owner |
| Recheck OCI Cost Analysis weekly (billing lags 24–48 h) | Calendar |
| Swap on the 4 GB edge once the Wazuh agent runs | Decision |
| Remaining VMs (DC01, LNX01, OPS01) | SF-03 / later phases |
| Phase B domain details: domain name, DNS provider, MX records in use | Owner |
| UF `sha512sum -c` OK line for WEB01 | Evidence capture |
| Live UF `inputs.conf` text into the SF-04 runbook (rsyslog file done 2026-12-09) | `cat` on WEB01 |
| Sanitized WEB01 `compose.yaml` in `infrastructure/web01/` (password → placeholder) | Copy from WEB01 |
| Git ↔ live alert drift: SF-NET-001 field names, SF-WEB-002 title | [detection/README.md](detection/README.md) |
| Why a single scan shows only 555–874 of 998 ports in the GW01 log (gap before disk) | Investigation, low priority |
| SF-04 evidence files (items 1–48) saved and sanitized (mask MACs from `ufw.log`) | Owner |
| Recheck the PostgreSQL sidecar listen address after each Splunk upgrade | Splunk upgrade |
| Decide whether to report the rsyslog 8.2312 `ossl` peer-name finding to Ubuntu (upstream main already changed) | Owner decision |
| GW01 `gw01-syslog` certificate serial not recorded | GW01 *Trust → Certificates* (i) |
| Delete snapshots `GW01-pre-dmz` (and older) once GW01 is stable | Stability check |
| Unidentified `vmware-vmx` process using ~14.5 GB during the WAZUH01 build (host CPU starvation) | Admin PowerShell `CommandLine` |
| WAZUH01 evidence files W01–W34 saved and sanitized (mask home + OCI public IPs); GW01 alias `WAZUH_AGENT` description fix; GW01 config backup after the DMZ rule | Owner |
| Delete snapshot `WAZUH01-base-install` once WAZUH01 is stable | Stability check |
| GW01 config backup + snapshot `GW01-pre-wazuh-agent` evidence; delete that snapshot when GW01 is stable | Owner |
| Re-apply GW01 extra syslog-ng file after any reinstall (not in `config.xml`); re-check plugin filter after plugin updates | Runbook SF-03 WAZUH01 step 7 |
| Per-agent silence alert for sf-edge01 and GW01 Wazuh agents (SF-OPS-001 sees `wazuh01/wazuh` as one source) | Next detection work |
| sf-edge01: confirm final SCA score 76 % (206/63) and that 35722 / sysstat stay clean on the next day's scan | Next scan |
| sf-edge01: re-check `nullok` in `/usr/share/pam-configs/unix` after `libpam-runtime` upgrades | Package upgrade |
| Update `sf-nsg-ssh` and `sf-nsg-wg` if the home public IP changes | Event |
| Host system drive 15.9 GiB free, below the ADR-0001 40 GiB floor — risk accepted 2026-12-15; reclaim candidates: SIEM01 `.vmem` files (2 × 8 GiB) | Owner, when space is needed |
| WS01: 3,719 events 2026-12-15 ~12:00–16:55 UTC stamped ~+11 h (time-zone incident) — kept; search that window by `_indextime` | Known data-quality issue (ADR-0016) |
| Splunkbase access (owner cannot sign in to splunk.com) → Windows / Sysmon add-ons, XML format | Owner |
| WS01 detection evidence X30–X45 (screenshots from the 2026-12-16 and 2026-12-20 sessions) saved and sanitized | Owner |
| More Windows detections (4104 decode/download, other privileged groups, clock skew); EID 8 `CtrlRoutine` / UF `bin` creators stay excluded narrowly if a rule touches them | Next detection work |
| Check-up open findings: B5 antispoof/egress split + spoof test, B6 GUI TOTP, B7 WEB01 ufw + `DOCKER-USER`, B8 delete snapshots only with the VM off (runbook), B10–B13 GW01 hardening | Check-up report |
| WEB01: weekly patch window until an internal apt cache (apt-cacher-ng) exists; container image digests still from 2026-12-08; 10 DMZ blocks right after the 16:41 reboot not yet identified | Next WEB01 work |
| Delete snapshot `WEB01-pre-b3-patch` with WEB01 powered off | After one stable day |
| Raspberry Pi OS and connectivity | Hardware details (microSD, power) |
| Log pipeline, detection, SOAR, AI integrations; Microsoft Sentinel (KQL) port | Later phases |
| License choice | Before public release |
