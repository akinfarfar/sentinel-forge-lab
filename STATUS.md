# Status

_Last updated: 2026-12-11 12:50 (UTC). Current phase: **SF-04 web attack-and-defense lab — Phase A (internal DMZ) done, SIEM01 log transport hardened; Phase B (public decoy) not started**._

## Phase overview

| Phase | State |
|---|---|
| SF-00 Foundation | **DONE** (2026-12-04) |
| SF-01 Cloud edge (OCI) | **DONE** (2026-12-06) — network, instance, OS baseline, €0 cost check VERIFIED; follow-ups below |
| SF-02 VMware lab network | **Core done** — networks, GW01 OPNsense, segment firewall policy live-tested (2026-12-06); follow-ups below (spoof test, reboot persistence, GW01 hardening) |
| SF-03 SIEM | **In progress** — Splunk 10.6.2.5 VERIFIED (2026-12-06); indexes, TCP 9997 receiving, GW01 syslog → index `network` VERIFIED (2026-12-07); host firewall + mutual TLS on 9997 and syslog 6514 VERIFIED (2026-12-09, ADR-0011); WAZUH01 next |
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

## PLANNED

| Item | Notes |
|---|---|
| Restrict lab internet egress (rule 5) to 80/443 (+ NTP if needed) | ADR-0006 |
| CLIENTS → SERVERS rules for AD (narrow ports) when DC01 exists | ADR-0006 |
| `os-wazuh-agent` on GW01 | SIEM phase (ADR-0005) |
| Patch window procedure for DMZ/ATTACK (TEMP rule on → Apply → update → off → Apply) as a runbook | ADR-0010 |
| More purple-team cycles (e.g. brute force, path traversal, command injection) with one detection each | ADR-0009 |
| Phase B public decoy on sf-edge01 (subdomain, Let's Encrypt, NSG 80/443, WireGuard to GW01) | ADR-0009 — separate approval |
| WAZUH01 (Wazuh 4.x manager only) → Splunk; Universal Forwarder on Windows | ADR-0007 |
| Renew Splunk Web certificate before 2028-01-12 (reminder 2027-12-12); lab leaf certificates before 2028-12-08 (reminder 2028-11-08); Web CA to 2031-12-10, Root CA to 2036-12-06 | ADR-0011 |
| CA rotation (new root, re-issue all leaf certificates) at the 2028 renewal or on suspected key compromise; CRL rejected 2026-12-11 (Splunk enforces CRLs only in FIPS mode) | ADR-0011 addendum |
| Same mTLS pattern for new log sources (WAZUH01, Windows UF, edge over WireGuard) | ADR-0011 |
| Block lab DNS bypass: egress 53/853 only from GW01 | ADR-0008 |
| Splunk license renewal reminder 2027-05-25 | ADR-0007 |
| DHCP for clients from GW01 or DC01; static addresses for servers | ADR-0004 |

## PENDING (not done — needs evidence, decision or approval)

| Item | Blocked on |
|---|---|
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
| Remaining VMs (DC01, WAZUH01, WS01, LNX01, OPS01) | SF-03 / later phases |
| Phase B domain details: domain name, DNS provider, MX records in use | Owner |
| WEB01 first `apt full-upgrade` evidence; UF `sha512sum -c` OK line | Evidence capture |
| Live UF `inputs.conf` text into the SF-04 runbook (rsyslog file done 2026-12-09) | `cat` on WEB01 |
| Sanitized WEB01 `compose.yaml` in `infrastructure/web01/` (password → placeholder) | Copy from WEB01 |
| Git ↔ live alert drift: SF-NET-001 field names, SF-WEB-002 title | [detection/README.md](detection/README.md) |
| Why a single scan shows only 555–874 of 998 ports in the GW01 log (gap before disk) | Investigation, low priority |
| SF-04 evidence files (items 1–48) saved and sanitized (mask MACs from `ufw.log`) | Owner |
| Recheck the PostgreSQL sidecar listen address after each Splunk upgrade | Splunk upgrade |
| Decide whether to report the rsyslog 8.2312 `ossl` peer-name finding to Ubuntu (upstream main already changed) | Owner decision |
| GW01 `gw01-syslog` certificate serial not recorded | GW01 *Trust → Certificates* (i) |
| Delete snapshots `GW01-pre-dmz` (and older) once GW01 is stable | Stability check |
| Wazuh agent + FIM on `sf-edge01` (via WAZUH01 → Splunk) | SF-03 |
| Raspberry Pi OS and connectivity | Hardware details (microSD, power) |
| Log pipeline, detection, SOAR, AI integrations; Microsoft Sentinel (KQL) port | Later phases |
| License choice | Before public release |
