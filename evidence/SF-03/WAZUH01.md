# Evidence SF-03: WAZUH01 (Wazuh manager → Splunk)

Runbook: [SF-03 WAZUH01](../../docs/runbooks/SF-03-wazuh01-manager.md) (steps `W1`–`W12`). Decision: [ADR-0012](../../docs/adr/ADR-0012-wazuh-manager-only-to-splunk.md).
Times are UTC. Screenshots taken during the build are in [screenshots/](screenshots/) once added (sanitized).

| # | File | Shows | Step | When | State |
|---|---|---|---|---|---|
| W01 | `w01-ip-free.txt` | 192.168.70.20 unanswered before use (ARP `INCOMPLETE`) | W1 | 12-12 | VERIFIED |
| W02 | `w02-vmx.txt` | `.vmx`: efi, vmxnet3, VMnet2, 2 vCPU, 4096 MB; guard with `-Name vmware,vmware-vmx` | W1 | 12-12 | VERIFIED |
| W03 | `w03-install.png` + `.txt` | `ip -br a` 192.168.70.20/24, default via .70.254, DNS .70.254 `sf.home.arpa`, `/` 46 G, EFI | W2 | 12-12 16:33 | VERIFIED |
| W04 | `w04-host-adapters.txt` | VMnet adapters *Not Present* → VMnet4 re-enabled → `SourceAddress 192.168.90.1`, 22 `True` | W2 | 12-12 16:47 | VERIFIED |
| W05 | `w05-ssh.txt` | Host key ED25519 `SHA256:RotjxRKW…mlX6rB6Y` console = client; `sshd -T` 5 settings; password login denied | W2 | 12-12 16:58 | VERIFIED |
| W06 | `w06-dpkg-repair.png` + `.txt` | RCU stall lines; `dpkg --audit` list; repair; after reboot 0 failed units, no new stalls | W2 | 12-12 17:20–17:40 | VERIFIED |
| W07 | `w07-snapshots.png` | `WAZUH01-base-install`, `WAZUH01-updated` | W2 | 12-12 17:41 | VERIFIED |
| W08 | `w08-wazuh-key.txt` | GPG fingerprint `0DCF CA55 … 2911 1145`, expiry 2027-05-15; key file SHA256 equal on WAZUH01 and cloud edge | W3 | 12-12 17:41 | VERIFIED |
| W09 | `w09-manager.txt` | `wazuh-manager 4.14.11-1` hold, `active`, `ss` 1514/1515/55000, `alerts.json` exists | W3 | 12-12 18:01 | VERIFIED |
| W10 | `w10-ufw.txt` | ufw rules; host tests 22 `True`, 1514/1515/55000 `False` | W3 | 12-12 18:41 | VERIFIED |
| W11 | `w11-uf-install.txt` | UF `.sha512` OK + equal to reference; `SplunkForwarder.service`; `splunkfwd` in `wazuh`; key 600, CSR CN `wazuh01-uf` | W4 | 12-13 12:29 | VERIFIED |
| W12 | `w12-offline-ca-signing.txt` | USB key hash OK; cert serial `3AB7232D…35B628F9`, to 2028-12-12, clientAuth, pubkey hash `ddcdb6d9…`; `ca-restore` shredded; `.srl` hash on USB = SIEM01 (`8994fcbc…`) | W4 | 12-13 12:35–13:10 | VERIFIED |
| W13 | `w13-splunk-wazuh.png` | `index=wazuh` 87 events from `wazuh01`, levels 3/5/7/8, timestamps parsed; `tcpin` shows `wazuh01` + `web01` | W4 | 12-13 13:10 | VERIFIED |
| W14 | `w14-authd.txt` | `use_password` line, `authd.pass` 640 `root:wazuh` (**value not recorded**; first value rotated) | W5 | 12-13 13:19 | VERIFIED |
| W15 | `w15-agent-siem01.png` + `.txt` | `001 siem01 Active`; 6 × rule 5710 from 192.168.90.1 in Splunk | W5 | 12-13 13:30 | VERIFIED |
| W16 | `w16-clock.txt` | Both hosts synchronized; offsets −1.4 ms (WAZUH01), +9.8 ms (SIEM01) | W6 | 12-13 13:31 | VERIFIED |
| W17 | `w17-gw01-dmz-rule.png` | DMZ rules: "WEB01 → WAZUH01 Wazuh agent" below the Splunk UF rule, above the blocks | W5 | 12-13 13:51 | VERIFIED |
| W18 | `w18-web01-agent-pkg.txt` | WAZUH01 ufw rule 3 (.60.10); `.deb` SHA256 = apt index `af1dd6e8…e89d`; copy via host; WEB01 hold + `active` | W5 | 12-13 13:51 | VERIFIED (WEB01-side hash not captured) |
| W19 | `w19-alias-not-loaded.png` + `.txt` | Live View blocks `.60.10 → .70.20:1515` by *Deny DMZ → private nets*; `pfctl -sr` rule present; table `WAZUH01` empty; alias `Loaded# 0` | W5 | 12-13 13:55–14:00 | VERIFIED (finding) |
| W20 | `w20-agent-web01.txt` + `.png` | Table shows 192.168.70.20; `Valid key received` 14:00:42; `Connected` 14:00:54; `002 web01 Active`; 6 × rule 5710 for `web01` | W5 | 12-13 14:00–14:03 | VERIFIED |
| W21 | `w21-gw01-update.png` + `.txt` | Plugin refused ("update to opnsense-26.7.11p1 is required"); repo `wazuh-agent 4.14.11`; after update `26.7.11p1`, `15.1-RELEASE-p8`, 102 rules, `WAZUH01` table, 6514/9997 ESTAB | W7 | 12-13 14:26–14:54 | VERIFIED (backup + snapshot screenshot not captured) |
| W22 | `w22-gw01-plugin-settings.png` | Final settings: audit only; IDS events, logcollector remote commands, active response, Wazuh remote commands **off**; SCA/inventory/FIM on | W7 | 12-13 14:59 | VERIFIED |
| W23 | `w23-agent-gw01.txt` + `.png` | WAZUH01 ufw rule 4 (.70.254); `003 gw01.sf.home.arpa Active`; Splunk 501 + 8 × 510 | W7 | 12-13 15:01 | VERIFIED |
| W24 | `w24-sshd-filter-finding.txt` | Audit log has `sshd-session` lines; copy file has only `audit[...]`; plugin filter `program("audit")`; `wazuh-logtest` → decoder `sshd`, rule 5710 | W7 | 12-13 15:02–15:04 | VERIFIED (finding) |
| W25 | `w25-sshd-fix.txt` + `.png` | Extra syslog-ng file, `SYNTAX-OK`, restart `OK`, file kept; `sshd-session` lines in copy file; 6 × 5710 agent 003 in Splunk | W7 | 12-13 15:06–15:07 | VERIFIED |
| W26 | `w26-rootcheck-rule.txt` + `.png` | 8 × 510 all `/boot/efi`; rule 100100 `KURAL-OK`, manager active; scan 16:04:14–16:04:25; Splunk 16:03–16:10 only 503/506 | W7 | 12-13 15:59–16:12 | rule loaded; confirmed in W35 |
| W27 | `w27-edge-precheck.txt` | Home IP = NSG source ("AYNI", value not recorded); `aarch64`; iptables INPUT ends `REJECT`; 51820 free | W8 | 12-14 11:20 | VERIFIED |
| W28 | `w28-edge-wg.txt` | `edge.key` 600 root; edge public key `EUgkSRv6…RPiAd2I=`; `wg show` (key = `edge.pub`), routes via `wg0` | W8 | 12-14 11:24–11:34 | VERIFIED |
| W29 | `w29-gw01-wg.png` | Instance `wg-edge` (`EpRCP0V5…3zwG8=`, 10.200.0.1/30); peer `sf-edge01` (allowed 10.200.0.2/32) | W8 | 12-14 11:29–12:04 | VERIFIED |
| W30 | `w30-oci-nsg.png` | `sf-nsg-wg` form: ingress, stateful, UDP 51820, home /32 (**IP masked**) | W8 | 12-14 11:41 | VERIFIED |
| W31 | `w31-tunnel-tests.txt` | Handshake 18 s ago, transfer both ways; `EDGE01_WG` table; rule lines; SIEM01 9997 timeout; iptables 51820 above REJECT; ufw rule 5 | W8 | 12-14 12:04–12:06 | VERIFIED |
| W32 | `w32-manager-timeout.txt` | tcpdump SYN → RST; `failed (Result: timeout)` 09:44:30; journal; no OOM; disk 53 %; Splunk last events 12-13 16:00–16:14 | W9 | 12-14 12:05–12:08 | VERIFIED (incident) |
| W33 | `w33-manager-fix.txt` | Drop-in, `TimeoutStartUSec=5min`, restart 25.3 s, 1514/1515 LISTEN; agents 001/003 Active; edge `nc 1515` succeeded | W9 | 12-14 12:11–12:25 | VERIFIED |
| W34 | `w34-edge-agent.txt` + `.png` | Key fingerprint; `wazuh-agent 4.14.11-1` arm64 hold; `Valid key` 12:27:01, `Connected` 12:27:21; `004 sf-edge01 Active`; SCA score 50; 6 × 5710 (**home IP masked**); Live View pass + wg0 ICMP default deny | W8 | 12-14 12:28–12:32 | VERIFIED |
| W35 | `w35-rule-100100.txt` + `.png` | Manager `active`, 001/003/004 Active; GW01 rootcheck 12:48:23–12:48:33; Splunk agent 003 last 10 min only 503 + 506, no 510 | W10 | 12-14 12:48–12:53 | VERIFIED |
| W36 | `w36-sf-wazuh-001.png` | Positive control `count=0` row; real SPL 0 rows (402 events); alert page; `rest` table (`*/15`, `-60m`, `> 0`, `2h`, severity 4) | W11 | 12-14 12:56–12:58 | VERIFIED |
| W37 | `w37-sf-wazuh-001-test.png` | Triggered Alerts: `SF-WAZUH-001-TEST` 13:02:00 UTC, High; clone deleted afterwards | W11 | 12-14 13:02 | VERIFIED |
| W38 | `w38-edge-reboot.txt` + `.png` | Uptime 9 min, kernel 7.0.0-1020, no failed units, 3 × active, handshake 15:48:03, iptables 51820, `NEEDRESTART-KSTA: 1`, `Connected` 15:40:03, 004 Active; Live View `wg0` pass with rule label | W12a | 12-14 15:40–15:49 | VERIFIED |
| W39 | `w39-cis-failed.csv` | 118 failed CIS checks (id, title) from Splunk, basis of the triage | W12b | 12-14 15:52 | VERIFIED |
| W40 | `w40-cis-batch1.txt` + `.png` | Pre-check; `SOZDIZIMI-OK`; `visudo` parsed OK; `B1-TAMAM`; sysctl / `/dev/shm` / masked / `SUDO-OK`; SCA 60 % | W12c | 12-14 15:56–16:01 | VERIFIED |
| W41 | `w41-sca-artefact.png` + `.txt` | 9 sshd checks failed 15:40:10 → passed 16:00 (19010); `/run/sshd` created 15:48; check command `sshd -T`; rule text 35643/35646/35654/35659 | W12d | 12-14 16:02–16:10 | VERIFIED (finding) |
| W42 | `w42-cis-batch2.txt` + `.png` | `sshd -T` 9 values; `B2-TAMAM`; new session with banner (**host user masked**); SCA 64 % (153/84) | W12e | 12-14 17:49 | VERIFIED |
| W43 | `w43-b3-inspection.txt` | cmdline, grub files, packages, AppArmor 26/9, timesync, accounts `!`/`*`, NOPASSWD, PAM, su, log modes, check texts 35509/35537/35719/35722/35725/35726 | W12f | 12-14 17:57 | VERIFIED |
| W44 | `w44-b3a.txt` + `.png` | `B3A-TAMAM`, 42 → 0 log files, sysstat UMASK, `su: Permission denied`, `SUDO-OK`; SCA 65 % | W12g | 12-14 17:59 | VERIFIED |
| W45 | `w45-b3b-pam.txt` + `.png` | PAM stack (auth/account/password), new session `YENI-OTURUM-SUDO-OK`, faillock empty; SCA 69 %, 13 PAM checks passed | W12g | 12-14 18:03–18:05 | VERIFIED |
| W46 | `w46-sca-findings.txt` | 35722 regex false positive (`unified-monitoring-agent.log`), 35588 main-file check, apt logs 644 | W12g | 12-14 18:05 | VERIFIED (finding) |
| W47 | `w47-b3c-reboot.txt` + `.csv` | grub.cfg count 0 (my regex) → 5 lines proven; post-boot cmdline, auditd 1/8192, `/run/sshd` 18:08; SCA 66 %, 55 changed checks (CSV) | W12g | 12-14 18:07–18:11 | VERIFIED |
| W48 | `w48-b3d-audit.txt` + `.csv` | check texts (b32, chacl, 35755), `B32-DESTEKLI`, `dosyada: 53 yuklu: 53`, `enabled 2`, `lost 0`; SCA 72 % (CSV) | W12g | 12-14 18:15–18:22 | VERIFIED |
| W49 | `w49-main-file-fixes.txt` + `.csv` | pwquality main file, audit 640; 7 checks passed; remaining 68 failed (CSV); 8 check texts + dpkg (telnet/ftp still installed — finding) | W12g | 12-14 18:24–18:28 | VERIFIED (incl. own error) |
| W50 | `w50-b3e.txt` + `.csv` + `.png` | `B3E-TAMAM`, purge list incl. `ubuntu-standard`, dpkg none, autoremove none; SCA 75 % (204/65, 279 total); 35675 vs 35687 check text; pwhistory `requisite` | W12g | 12-14 18:29–18:34 | VERIFIED |

Masking: keep lab IPs, fingerprints and serials; **never** include the enrollment password, UF admin password,
private keys or the CA passphrase.
