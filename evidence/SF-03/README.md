# SF-03 evidence index

Evidence for the [SF-03 SIEM01 / Splunk runbook](../../docs/runbooks/SF-03-siem01-splunk.md),
[ADR-0007](../../docs/adr/ADR-0007-splunk-centric-siem.md) and the DNS incident [ADR-0008](../../docs/adr/ADR-0008-gw01-dns-over-tls.md).
All times **UTC, 2026-12-06** (time the result was shown with output or screenshot). Keep originals **outside Git**;
commit only sanitized copies or text excerpts.

## Masking rules for this phase

- Home LAN → `<HOME_LAN>/24`; no ISP name, router serial/MAC, Windows user name or host name.
- **Never commit** the Splunk license file or its contents (license hash/GUIDs), `user-seed.conf`, the Splunk admin
  password, `/opt/splunk/etc/auth/` keys, `splunk.secret`, or GW01 `config.xml`.
- Lab IPs (192.168.70/80/90/124.x), public resolver IPs (Quad9, 1.1.1.1, TEST-NET), SSH host-key and certificate
  fingerprints may stay.
- Crop screenshots to page content (no bookmarks, no e-mail address on the Splunk account page).

## Expected files

| # | File (suggested name) | Content | Step | Time (UTC) | State |
|---|---|---|---|---|---|
| 1 | `01-ubuntu-gpg-verify.txt` | `gpg --verify` "Good signature", key fingerprint 8439 38DF … EFE2 1092, `SHA256SUMS` line, host `Get-FileHash` | 1 | 14:22 | VERIFIED |
| 2 | `02-siem01-vmx-excerpt.txt` | `firmware`, `ethernet0.virtualDev = vmxnet3`, `vnet VMnet2`, `memsize`, `numvcpus` (MAC masked) | 2–3 | 14:48 | VERIFIED |
| 3 | `03-ubuntu-installed.txt` | `lsb_release -a`, `uname -r`, `ip -br a`, `df -h /` | 4 | 15:04 | VERIFIED |
| 4 | `04-host-routes.txt` | `route print` lab routes (persistent) + `Test-NetConnection 192.168.70.10 -Port 22` True from 192.168.90.1 | 5 | 15:04 | VERIFIED |
| 5 | `05-ssh-hostkey-sshd-T.txt` | Console `ssh-keygen -lf` = client prompt; `sshd -T` five values | 6 | 15:09 | VERIFIED |
| 6 | `06-ssh-negative-test.txt` | `ssh -o PubkeyAuthentication=no` → `Permission denied (publickey).` | 6 | 15:09–15:35 | VERIFIED |
| 7 | `07-snapshot-base-install.png` | Snapshot Manager: `SIEM01-base-install` (taken 15:09) | 7 | 16:01 | VERIFIED |
| 8 | `08-full-upgrade-reboot.txt` | 36 packages upgraded; after reboot kernel 6.8.0-155, 0 failed units, 0 upgradable | 7 | 15:25 / 15:35 | VERIFIED |
| 9 | `09-fw-live-tests.txt` | Test results table (rules 1–5) from the SIEM01 console | 8 | 15:57 | VERIFIED |
| 10 | `10-fw-live-view.png` | GW01 Live View: "Deny lab → GW01 mgmt", "Deny lab → private nets" entries (home IP masked) | 8 | 16:01 | VERIFIED |
| 11 | `11-dns-servfail.txt` | `dig @192.168.70.254` SERVFAIL vs `dig @1.1.1.1` answer; 0-byte download failing `sha512sum -c` | ADR-0008 | 17:17–17:19 | VERIFIED |
| 12 | `12-dns-interception-proof.txt` | `drill` UDP 127 B vs TCP 484 B; `drill @192.0.2.1` answered over UDP, failed over TCP (GW01 + host) | ADR-0008 | 17:35 | VERIFIED |
| 13 | `13-router-no-dns-filter.png` | ISP router: DNS redirect / URL / MAC / parental filters off (model, serial, IPs masked) | ADR-0008 | 17:58 | VERIFIED |
| 14 | `14-dot-config-tests.txt` | `dot.conf` excerpt; `drill -D isc.org` `ad`; `dnssec-failed.org` SERVFAIL; `tcpdump` only TCP/853 | ADR-0008 | 18:33 | VERIFIED |
| 15 | `15-splunk-sha512.txt` | `sha512sum -c` → OK (expected value from the Splunk download page) | 10 | 18:47 | VERIFIED |
| 16 | `16-splunk-service.txt` | `id splunk`, `systemctl is-enabled/is-active Splunkd`, `ss -ltnp` 8000/8089, `du -sh /opt/splunk`, seed file gone | 11 | 18:47 | VERIFIED |
| 17 | `17-snapshot-pre-splunk.png` | Snapshot Manager: `SIEM01-pre-splunk` (taken 18:36) | 11 | 18:57 | VERIFIED |
| 18 | `18-splunk-license.png` | Licensing page: Enterprise group, 10,240 MB, valid, expiry (license hash cropped) | 12 | 18:57 | VERIFIED |
| 19 | `19-splunk-about.png` | About: 10.6.2.5, build b07ce3b48d58 | 12 | 18:57 | VERIFIED |
| 20 | `20-splunk-web-cert.txt` | `openssl x509` (console) vs browser fingerprint; `http://` → connection reset | 13 | 19:07 | VERIFIED |
| 21 | `21-spoof-egress-test.txt` | Spoofed SERVERS source from a CLIENTS VM; per-segment egress split | — | — | PENDING (needs CLIENTS VM) |
| 22 | `22-gw01-config-backup.txt` | Proof a `config.xml` backup exists outside Git (file name, date, hash — not content) | ADR-0008 | — | PENDING |

## Screenshots

Sanitized screenshots in time order: [SCREENSHOTS.md](SCREENSHOTS.md).
