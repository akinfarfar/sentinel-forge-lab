# SF-04 evidence index

Evidence for the [SF-04 runbook](../../docs/runbooks/SF-04-web-dmz-lab.md), the [SIEM01 transport hardening runbook](../../docs/runbooks/SF-04-siem01-transport-hardening.md) (items 27–41, [ADR-0011](../../docs/adr/ADR-0011-authenticated-log-transport.md)), [ADR-0009](../../docs/adr/ADR-0009-web-attack-defense-layer.md),
[ADR-0010](../../docs/adr/ADR-0010-dmz-attack-firewall-policy.md) and the [detections](../../detection/README.md).
Times **UTC** (when the result was shown with output or a screenshot). Keep originals **outside Git**;
commit only sanitized copies or text excerpts.

## Masking rules for this phase

- Same as SF-03 (home LAN, ISP, Windows user, host name, MACs → last octet only, no e-mail).
- **Never commit:** WEB01 `/opt/sf-web/.env`, the DVWA database password, the UF / Splunk `user-seed.conf` or admin
  password, session cookies (DVWA `PHPSESSID`, Juice Shop tokens) visible in browser dev tools or in audit-log
  `Cookie` headers, GW01 `config.xml`, the OCI edge public IP.
- Lab IPs (192.168.50/60/70/80/90.x, 172.18.0.x Docker bridge), CRS rule IDs, image digests, key / certificate
  fingerprints may stay.
- Audit-log excerpts: cut the `Cookie` header before committing.

## Expected files

| # | File (suggested name) | Content | Step | Date / time (UTC) | State |
|---|---|---|---|---|---|
| 1 | `01-splunk-indexes-9997.txt` | `btool indexes list web --debug`, `ss -ltnp` 9997, `kvstore-status` ready | 1 | 12-07 11:06 | VERIFIED |
| 2 | `02-rsyslog-5514.txt` | `rsyslogd -N1`, `ss` 5514, `logger` test file, `logrotate -d` | 2 | 12-07 11:14 | VERIFIED |
| 3 | `03-gw01-remote-log.png` | GW01 remote logging target TCP 192.168.70.10:5514 RFC 5424 | 3 | 12-07 11:19 | VERIFIED |
| 4 | `04-splunk-filterlog-fields.png` | filterlog block search with `rule_label`, `src_ip`, `dest_port` columns | 3 | 12-07 11:40 | VERIFIED |
| 5 | `05-vmnet5-6-editor.png` | Virtual Network Editor: VMnet5/6 host-only, no host adapter, DHCP off | 4 | 12-07 12:44 | VERIFIED |
| 6 | `06-gw01-nic-renumbering.txt` | MAC loop before/after, `pciSlotNumber` lines, console banner after reassignment | 4 | 12-07 12:52–13:11 | VERIFIED |
| 7 | `07-gw01-pfctl-dmz-attack.txt` | `pfctl -sr` lines for vmx1 / vmx3 with labels | 5 | 12-07 15:55 | VERIFIED |
| 8 | `08-gw01-config-backups.txt` | Backup file names + dates (not content); post-rules backup `…-20261209111423.xml` (90 KB) | 5 | 12-08 09:21; 12-09 11:14 | VERIFIED |
| 9 | `09-web01-install-ssh.txt` | `ip -br a`, route, host key on console vs client, `sshd -T`, password denied | 6a | 12-08 10:03–10:26 | VERIFIED |
| 10 | `10-web01-full-upgrade.txt` | First `apt full-upgrade` output | 6a | — | PENDING |
| 11 | `11-docker-stack.txt` | `docker compose ps` (digests), `ss -ltnp` 80/443 only, app-network egress test BLOCKED / edge OPEN | 6b | 12-08 11:01–11:08 | VERIFIED |
| 12 | `12-uf-sha512-forwarding.txt` | UF `.deb` SHA512 OK, `ss` ESTAB to 9997, Splunk `stats count by source` | 6c | 12-08 11:17 | VERIFIED (sha512 line not shown) |
| 13 | `13-live-view-uf-pass.png` | Live View 192.168.60.10 → 192.168.70.10:9997 pass | 6c | 12-08 11:22 | VERIFIED |
| 14 | `14-web01-ntp-egress-closed.txt` | `timesync-status` (.60.254, stratum 2), `curl` → EGRESS-CLOSED | 6d | 12-08 11:40 | VERIFIED |
| 15 | `15-kali-gpg-verify.txt` | `gpg --verify` Good signature, key 827C 8569 … C8D5 E4C5, checksum = host hash | 7 | 12-08 12:12 | VERIFIED |
| 16 | `16-kali01-fw-tests.txt` + `.png` | KALI01 curl/nc results + Live View blocks | 7 | 12-08 13:21–13:23 | VERIFIED |
| 17 | `17-sqli-detection.png` | Step 8b statistics (398 events, 28 rules, status 200/302) | 8b | 12-08 14:32 | VERIFIED |
| 18 | `18-waf-dvwa-on.txt` | `MODSEC_RULE_ENGINE=On`; KALI01 403 / 200 | 8c | 12-08 14:35 | VERIFIED |
| 19 | `19-sf-web-001-fired.png` | Triggered Alerts: SF-WEB-001 14:45 | 8d | 12-08 14:47 | VERIFIED |
| 20 | `20-nmap-sf-net-001.txt` + `.png` | nmap output; Splunk port-count table; SF-NET-001 trigger history 16:25 | 8e | 12-08 16:05–16:25 | VERIFIED |
| 21 | `21-log-loss-check.txt` | GW01 filter log count 1,677 vs Splunk 1,677 | 8e | 12-08 16:15–16:16 | VERIFIED |
| 22 | `22-xss-and-fp-baseline.png` | 941xxx hits from KALI01; host baseline 920350 / 920420 / 949110 | 9a–9b | 12-08 16:34 | VERIFIED |
| 23 | `23-fp-socketio-event.png` | Audit event: `POST /socket.io/…`, `text/plain;charset=UTF-8`, score 8 (cookie cropped) | 9b-2 | 12-08 16:47 | VERIFIED |
| 24 | `24-tuning-verification.png` | `/socket.io/` no rule, `/rest/sf-test` 920420; `nginx -t` OK + healthy | 9b-3 | 12-08 16:52–16:58 | VERIFIED |
| 25 | `25-waf-juice-on-no-fp.png` | KALI01 403 / 200; timechart: no 403 for the host after the switch | 9c–9d | 12-08 17:04–17:06 | VERIFIED |
| 26 | `26-sf-web-002-fired.png` | Triggered Alerts with all three detections | 9e | 12-08 17:20 | VERIFIED |
| 27 | `27-siem01-ufw-rules.txt` | `ufw status numbered verbose`: default deny in, 22/8000 from .90.0/24, 9997 from .60.10, 5514 from .70.254 | H1 | 12-09 10:04 | VERIFIED |
| 28 | `28-siem01-ufw-negative.txt` | Host → 5514 / 8089 / 5432 `True` before, `False` after; `[UFW BLOCK]` lines (**MACs masked**) | H1 | 12-09 ≤10:04 | VERIFIED |
| 29 | `29-siem01-ufw-positive.txt` | UF `ESTAB` 9997, GW01 filterlog still written, new SSH + Splunk Web reload OK; postgres `0.0.0.0:5432` line | H1 | 12-09 10:04 | VERIFIED |
| 30 | `30-lab-ca.txt` | `CA-KEY-OK`, CA subject, SHA256 fingerprint `E3:65:FE:3A…6F:8C:09`, validity | H2 | 12-09 ≤11:04 | VERIFIED |
| 31 | `31-s2s-certs.txt` | `siem01-s2s` / `web01-uf` verify OK, SAN, EKU; web01-uf cert ↔ key pubkey hash `a6d06d…` | H2 | 12-09 ≤11:04 | VERIFIED |
| 32 | `32-9997-mtls-config.txt` | SIEM01 `sf_receiver` + WEB01 `sf_web_uf` files (paths only, no keys); UF `ESTAB` after restart | H3 | 12-09 ≤11:04 | VERIFIED |
| 33 | `33-9997-negative.txt` | Plaintext → `wrong version number`; no cert → alert 116; wrong CN on UF → 0 conns + CN mismatch; restored → 1 | H3 | 12-09 ≤11:04 | VERIFIED |
| 34 | `34-9997-lag.png` | `_internal host=web01` per minute (both pages): no empty minute, lag peak 350 s at 10:52 → ~3 s | H3 | 12-09 11:04 | VERIFIED |
| 35 | `35-siem01-syslog-cert.txt` | `rsyslogd -v`, `rsyslog-openssl` / `-gnutls` policy; `siem01-syslog.crt: OK`, serial `3AB7232D…35B628F2`, SAN, EKU, key hash `d34bf05a…` | H4–H5 | 12-09 11:15 | VERIFIED |
| 36 | `36-gw01-trust.png` | GW01 Authorities (SF Lab Root CA, fingerprint dialog = `E3:65…8C:09`), Certificates (`gw01-syslog client`, clientAuth, issuer SF Lab Root CA) | H4 | 12-09 11:26–11:29 | VERIFIED |
| 37 | `37-rsyslog-6514-listener.txt` | AppArmor profile lines, `/etc/rsyslog.d/tls` modes, `rsyslogd -N1`, `ss` 5514+6514, no AppArmor deny, ufw rule, `s_client` verify 0 + alert 116 | H5 | 12-09 11:32 | VERIFIED |
| 38 | `38-gw01-cutover.png` + `.txt` | GW01 *Edit destination* TLS(4) 6514 cert; `ss` before (5514) / after (6514 only); filterlog 11:40:08; Splunk 11:10–11:40 | H5 | 12-09 11:35–11:40 | VERIFIED |
| 39 | `39-syslog-negative-ossl.txt` | Host → 6514 `False`; plaintext not written; **ossl:** `SF-TEST-CN-sf-test-wrong` written (12:30:33) | H6 | 12-09 12:30 | VERIFIED (finding) |
| 40 | `40-syslog-negative-gtls.txt` | gtls: journal `peer name not authorized … CN: sf-test-wrong`; only `SF-TEST2-CN-gw01-syslog` written; `TEMIZLIK-OK` | H6 | 12-09 12:50 | VERIFIED |
| 41 | `41-5514-removed.txt` + `.png` | Only 6514 LISTEN, GW01 `ESTAB`, ufw 4 rules, `lmnsd_gtls`/`ptcp` only, `logger` 5514 refused; Splunk 12:24–12:54 (both pages) no empty minute | H7 | 12-09 12:52–12:56 | VERIFIED |

| 42 | `42-splunk-web-before.txt` | `btool web list settings --debug` (TLS from `system/local`), old cert `SplunkCommonCA` `3B:BF…B1:10` | H8 | 12-11 10:04 | VERIFIED |
| 43 | `43-web-ca.txt` | `WEBCA-KEY-OK`; Web CA subject, SHA256 `34:5D…E9:BD`, `pathlen:0`, name constraints; `siem01-web.crt: OK`, SAN, key hash `518ac55d…`; `example.com` → `error 47 permitted subtree violation` | H8 | 12-11 10:04 | VERIFIED |
| 44 | `44-splunk-web-new-cert.txt` | `web.conf` head, `btool`; restart; `s_client` issuer SF Lab Web CA, verify 0, SHA256 `08:8F…DF:17`; 9997 + 6514 ESTAB | H8 | 12-11 10:07–10:11 | VERIFIED |
| 45 | `45-windows-trust-browser.png` + `.txt` | SHA1 `DA39A8A2…` SIEM01 = file = store (`CurrentUser\Root`); browser without warning; certificate viewer SHA-256 `088fe1dd…513df17` | H8 | 12-11 10:11–10:13 | VERIFIED |
| 46 | `46-postgres-readonly.txt` | `ss` sidecar ports (only 5432 on 0.0.0.0), postgres command line `-h 0.0.0.0` (**`$8$` value removed**), `btool` `[postgres]`, `pg_hba.conf` | H9 | 12-11 10:21–10:26 | VERIFIED |
| 47 | `47-postgres-disable-test.txt` | `sf_hardening` `disabled = true`; ports/process gone; ERROR 2 / 2 / 1,125 per 10 min; `kvstore … ping … Connection refused` | H9 | 12-11 10:32–10:51 | VERIFIED (test failed → rollback) |
| 48 | `48-postgres-rollback.txt` | App removed, restart 10:58; 5432/6432 back; `kvstore-status` ready; ERROR 1; 9997 + 6514 `ESTAB` | H9 | 12-11 11:00 | VERIFIED |
| 49 | `49-ca-usb-bitlocker.txt` + `.png` | `manage-bde -status`: Fully Encrypted, 100,0%, Protection On, Unlocked; drive icon | H10 | 12-11 12:21–12:24 | VERIFIED |
| 50 | `50-ca-usb-hashes.txt` | Reference `sha256sum` on SIEM01 = `Get-FileHash` on the drive for both `.key`/`.srl`; `.pem` on drive = SIEM01 (6 files) | H10 | 12-11 12:24–12:29 | VERIFIED |
| 51 | `51-ca-restore-drill.txt` | `~/ca-restore` 700; first lab attempt `bad decrypt` (typo); `LAB-KEY-OK`, `WEB-KEY-OK`; shred → `TEMIZ` | H10 | 12-11 12:27–12:30 | VERIFIED |
| 52 | `52-ca-keys-removed.txt` | `ls -la ~/sf-pki` (+`web`) without CA keys, `find` → `KEY-YOK`; rsyslog/Splunkd active, 9997 + 6514 ESTAB, web 303; SIEM01 `.vmsn` dated 2026-12-06 | H10 | 12-11 12:33–12:34 | VERIFIED |
| 53 | `53-service-key-copies-removed.txt` | Public-key hash copy = deployed: `MATCH` ×3 (`527f03b7…`, `d34bf05a…`, `518ac55d…`); shred → `KOPYA-KEY-YOK`; rsyslog + Splunkd active | H10 | 12-11 12:39 | VERIFIED |
| 54 | `54-*.png` (3) | After the 13:27 call-home change: AWS, Fastly and apt :80 gone; 185.125.190.105–110:443 still blocked, every hour at ~:20 | N1 | 12-20 17:28–17:46 | VERIFIED |
| 55 | `55-web01-snapd-trigger.txt` | `journalctl` 17:20–17:30: `snapd` start 17:24:18, `api.snapcraft.io/.../sections` timeout; `snapd` starts vs syscollector starts (13:22–17:24) match within 1–5 s; `snap list` empty; docker = `docker.io` | N1 | 12-20 17:47 | VERIFIED |
| 56 | `56-web01-snapd-purge.txt`, `56-quiet-after-purge.png` | Snapshot `WEB01-pre-snapd-purge`; `apt-get purge snapd` (also removed metapackage `ubuntu-server-minimal`); `dpkg --audit` clean, no snap units, binary or state; 18:24 syscollector OK; 0 blocks from WEB01 18:00–18:30 | N2 | 12-20 17:56–18:31 | VERIFIED |
| 57 | `57-filterlog-control.png`, `57-dmz-baseline-7d.png` | Positive control 49 filterlog events in 10 min; 7-day DMZ blocks: only WEB01 → internet 443/80 (12-15: 235, 12-20: 891), no private destinations | N3 | 12-20 18:31 | VERIFIED |
| 58 | `58-sf-net-002-*.png` | SF-NET-002 precheck (1 row, last 17:47:40), Save As Alert dialog, `rest`: `*/5`, `-24h`/`+1d`, 60m, `src_ip,dest_scope`, severity 4 | N4 | 12-20 18:33–18:34 | VERIFIED |
| 59 | `59-sf-net-002-fired.png` | Test 18:36:38 (1.1.1.1:443 and 192.168.80.10:445, both `exit=124`); `_audit` alert_fired 18:40:01.758, `triggered_alerts=2` | N5 | 12-20 18:40–18:47 | VERIFIED |
Step column `H1`–`H10` = steps of the [SIEM01 transport hardening runbook](../../docs/runbooks/SF-04-siem01-transport-hardening.md).
Step column `N1`–`N5` = SF-NET-002 build on 2026-12-20 (N1 quiet check and cause, N2 fix, N3 baseline, N4 alert, N5 test), written up in
[case SF-IR-001](../../docs/cases/SF-IR-001-web-dmz-attack.md) F6 and Follow-up.
Masking for items 27–53: keep certificate fingerprints, serials and lab IPs; **never** include private keys, the
CA passphrase, or full MACs from `ufw.log`.

## Screenshots

Sanitized screenshots in time order: [SCREENSHOTS.md](SCREENSHOTS.md).
