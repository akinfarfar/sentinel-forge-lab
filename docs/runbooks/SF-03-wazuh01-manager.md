# SF-03 Runbook: WAZUH01 (Wazuh manager only → Splunk)

_Steps 1–2 performed and **VERIFIED 2026-12-12 (UTC)**, steps 3–7 **2026-12-12 / 2026-12-13 (UTC)**, steps 8–12 **2026-12-14 (UTC)**._
Decision: [ADR-0012](../adr/ADR-0012-wazuh-manager-only-to-splunk.md). Transport pattern: [ADR-0011](../adr/ADR-0011-authenticated-log-transport.md).
Live config copies: [infrastructure/wazuh01/](../../infrastructure/wazuh01/README.md). Evidence: [evidence/SF-03/WAZUH01.md](../../evidence/SF-03/WAZUH01.md).

Each step: **goal → principle → command → expected → verification → rollback** (+ problems met / lessons).

## Result at a glance

| Item | State |
|---|---|
| WAZUH01 VM: 2 vCPU, 4096 MB, 50 GB (HDD), UEFI, vmxnet3 on VMnet2; Ubuntu 24.04.5, 192.168.70.20/24 via .70.254 | VERIFIED |
| SSH key only (`sf-wazuh01`), host key ED25519 `SHA256:RotjxRKW…mlX6rB6Y` verified on console | VERIFIED |
| Snapshots `WAZUH01-base-install`, `WAZUH01-updated` | VERIFIED |
| `wazuh-manager` 4.14.11-1, held; 1514 / 1515 / 55000 listening; ufw allows 1514/1515 per agent only | VERIFIED |
| Splunk UF 10.6.2.5 → SIEM01:9997 mTLS (CN `wazuh01-uf`, cert from offline lab CA) → index `wazuh` | VERIFIED |
| Enrollment password (`use_password`), rotated once after exposure | VERIFIED |
| Agents 001 `siem01`, 002 `web01` Active; SSH failures from the host → rule 5710 alerts in Splunk for both | VERIFIED |
| GW01 26.7.11p1, `os-wazuh-agent` → agent 003 `gw01.sf.home.arpa` Active; remote commands + active response off; sshd → 5710 in Splunk | VERIFIED |
| Rootcheck `/boot/efi` (FAT) false positive silenced with local rule 100100 | VERIFIED 2026-12-14 (step 10) |
| Manager start timeout at boot fixed (`TimeoutStartSec=300`) | VERIFIED |
| WireGuard GW01 ↔ sf-edge01 ([ADR-0014](../adr/ADR-0014-wireguard-gw01-edge-tunnel.md)); agent 004 `sf-edge01` Active; SSH failures → 5710 in Splunk | VERIFIED |
| Splunk alert SF-WAZUH-001 "Wazuh index silent" (manager-down / UF-stopped detection) | VERIFIED (positive test fired) |
| sf-edge01 reboot (all tunnel/agent/firewall config persistent); CIS SCA 50 → 76 % ([ADR-0015](../adr/ADR-0015-edge-cis-baseline-and-exceptions.md)); 63 failed checks are documented exceptions | VERIFIED |

## Conventions

- **Host guard** in every Linux block: `if [ "$(hostname)" = wazuh01 ]; then … else echo "YANLIS MAKINE: $(hostname)"; fi`.
  Every block says where it runs: **host PowerShell**, **WAZUH01**, **SIEM01**, **WEB01**, **GW01**.
- **Host-side guard for `.vmx` edits:** `Get-Process -Name vmware,vmware-vmx -ErrorAction SilentlyContinue` must be
  empty. `Get-Process vmware*` is wrong: it also matches the always-running `vmware-authd` / `vmware-usbarbitrator`
  services and blocks forever.
- **Long `apt` runs** (full-upgrade, package installs) on the VM console or inside `tmux`, never in a plain SSH
  session that might drop.
- **Secrets** (enrollment password, UF admin password, key passphrases) are typed with `read -rsp` or shown only on
  the console, never in output that is pasted anywhere.

## Step 1: VM

- **Goal:** a VM that matches ADR-0001 / ADR-0004 before the OS is installed.
- **Principle:** the VMware wizard picks `e1000` and BIOS; the lab standard is `vmxnet3` + UEFI. Edit `.vmx` only
  with VMware closed, keep a `.vmx.bak`.
- **Done:** `<LAB_HDD>\SentinelForge\VMs\WAZUH01`, 2 vCPU, 4096 MB, 50 GB; `.vmx`: `firmware = "efi"`,
  `ethernet0.virtualDev = "vmxnet3"`, `ethernet0.connectionType = "custom"`, `ethernet0.vnet = "VMnet2"`; ISO
  attached by path (wizard had left it on *auto detect*). Address 192.168.70.20 checked free first (ARP `INCOMPLETE`).
- **Rollback:** restore `.vmx.bak`.

## Step 2: OS, SSH, baseline

- **Install:** Ubuntu 24.04.5 (ISO verified in SF-03 step 1), static 192.168.70.20/24, gateway + DNS
  192.168.70.254, search `sf.home.arpa`, LVM `/` 46 GB, user `sfadmin`, OpenSSH on, no snaps.
- **SSH:** key `~/.ssh/sf-wazuh01` (ED25519, passphrase in the password manager); host key fingerprint read on the
  console and compared with the client's first-connect prompt (TOFU done right). Drop-in
  `/etc/ssh/sshd_config.d/10-sentinel-forge.conf`: `PasswordAuthentication no`, `KbdInteractiveAuthentication no`,
  `PermitRootLogin no`, `X11Forwarding no`, `MaxAuthTries 3`; checked with `sshd -T`; negative test
  `ssh -o PubkeyAuthentication=no …` → `Permission denied (publickey)`.
- **Time:** UTC, `systemd-timesyncd` to Ubuntu's default pool. SERVERS cannot use GW01 as NTP (the LAB_SEG
  RFC1918 block stops UDP 123 to .70.254), same as SIEM01.
- **Snapshots:** `WAZUH01-base-install` (before updates), `WAZUH01-updated` (after full-upgrade + reboot).

### Problems met

1. **Host could not reach the lab** (SSH timeout). Cause: the VMnet1/4/8 host adapters had been disabled in
   Windows *Network Connections*; traffic left via the home LAN. Re-enabling VMnet4 restored `192.168.90.1`.
   Check first: `Test-NetConnection 192.168.70.20 -Port 22` → `SourceAddress` must be `192.168.90.1`.
2. **Broken dpkg after an interrupted upgrade.** `unattended-upgrades` ran at first boot while a manual
   `full-upgrade` ran over SSH; the session died mid-unpack (systemd, udev, netplan unpacked but not configured).
   The VM also showed RCU stalls / hung tasks (vCPU starved on the host). Fixed on the console:
   `sudo dpkg --configure -a`, `sudo apt -f install`, `sudo apt full-upgrade`, reboot → 0 failed units, no new stalls.
3. **False "clean" check:** `dpkg --audit && echo OK` printed OK while packages were broken — `dpkg --audit`
   exits 0 even when it lists problems. Correct test: `[ -z "$(dpkg --audit)" ] && echo DPKG-TEMIZ`.

## Step 3: Wazuh manager

- **Goal:** manager 4.14.11 from the official repo, version fixed, only needed ports reachable.
- **Principle:** trust the repo key by fingerprint from two network paths; pin the version so an unattended
  upgrade cannot move the manager behind its agents' backs.
- **Commands (WAZUH01):**

  ```bash
  curl -fsSL https://packages.wazuh.com/key/GPG-KEY-WAZUH | sudo gpg --dearmor -o /usr/share/keyrings/wazuh.gpg
  gpg --show-keys --with-fingerprint /usr/share/keyrings/wazuh.gpg     # 0DCF CA55 47B1 9D2A 6099 5060 96B3 EE5F 2911 1145
  echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" \
    | sudo tee /etc/apt/sources.list.d/wazuh.list
  sudo apt-get update && sudo apt-get install wazuh-manager=4.14.11-1 && sudo apt-mark hold wazuh-manager
  sudo systemctl enable --now wazuh-manager
  sudo ufw default deny incoming && sudo ufw allow from 192.168.90.0/24 to any port 22 proto tcp comment 'SSH from mgmt'
  sudo ufw allow from 192.168.70.10 to any port 1514,1515 proto tcp comment 'Wazuh agent SIEM01'
  sudo ufw enable
  ```

- **Verification:** key file SHA256 identical when downloaded on WAZUH01 and on the cloud edge (independent path);
  `systemctl is-active wazuh-manager` → `active`; `ss -tlnp` shows 1514 (remoted), 1515 (authd), 55000 (API);
  from the host: 22 `True`, 1514 / 1515 / 55000 `False`.
- **Note:** the key expires **2027-05-15** (reminder in STATUS).
- **Rollback:** `sudo apt-mark unhold wazuh-manager && sudo apt purge wazuh-manager`; remove `wazuh.list`.

## Step 4: Alerts to Splunk (UF over 9997 mTLS)

- **Goal:** every Wazuh alert lands in Splunk index `wazuh`, authenticated like WEB01 (ADR-0011).
- **Principle:** the private key never leaves WAZUH01; the CA key is offline and comes back only for signing.

1. **UF install (WAZUH01):** package downloaded on WAZUH01, `.sha512` OK and equal to the reference value recorded
   for WEB01; installed, `boot-start` as user `splunkfwd` (systemd `SplunkForwarder.service`), random admin
   password via `user-seed.conf`. `splunkfwd` added to group `wazuh`.
2. **Key + CSR (WAZUH01):** RSA 3072 key in `/opt/splunkforwarder/etc/auth/sf/` (dir 700, file 600 `splunkfwd`),
   CSR CN `wazuh01-uf`.
3. **Signing (SIEM01, offline CA flow):** unlock the BitLocker USB on the host (a locked drive shows only
   *Unknown error*), copy the lab CA key into `~/ca-restore` (700), check its hash, sign with
   `-CAserial ~/sf-pki/sf-lab-ca.srl` and the client extension file, `shred` the key copy, copy the updated
   `.srl` back to the USB and compare hashes. Result: serial `3AB7232D…35B628F9`, valid to 2028-12-12,
   EKU clientAuth, public key hash equal to the WAZUH01 key.
4. **SIEM01:** index `[wazuh]` (5 GB, 90 days) in `sf_indexes`; new app `sf_wazuh_props` (JSON, timestamp from
   `"timestamp"`, `export = system`); `sslCommonNameToCheck = web01-uf, wazuh01-uf`; ufw 9997 from 192.168.70.20.
5. **WAZUH01:** app `sf_wazuh_uf` (outputs / server / inputs, see `infrastructure/wazuh01/`), certificate files 600.

- **Verification:** Splunk `index=wazuh` → events from `wazuh01`, levels 3/5/7/8, `_time` equal to the alert
  timestamp; *Monitoring Console → Forwarders* / `tcpin` shows `wazuh01` and `web01`.
- **Problem met:** `sudo chmod 600 $S/*` failed — the shell expands the glob before `sudo` in a 700 directory.
  Use `sudo sh -c 'chmod 600 /opt/splunkforwarder/etc/auth/sf/*'`.
- **Rollback:** remove app `sf_wazuh_uf`, restart UF; remove `wazuh01-uf` from the CN list and the 9997 ufw rule.

## Step 5: Enrollment and agents

1. **Password enrollment (WAZUH01):** `<use_password>yes</use_password>` in the `<auth>` block
   (backup `~/ossec.conf.bak`), random password in `/var/ossec/etc/authd.pass` (640 `root:wazuh`), restart.
   The first password was exposed in pasted output → **rotated**, new value shown only on the console.
2. **SIEM01 agent:** same repo + fingerprint check, `WAZUH_MANAGER=192.168.70.20 WAZUH_AGENT_NAME=siem01
   apt-get install wazuh-agent=4.14.11-1`, hold, password file, enable → **001 siem01 Active**.
3. **WEB01 agent (DMZ):**
   - GW01 (owner-approved): aliases `WAZUH01` = 192.168.70.20 and `WAZUH_AGENT` = 1514, 1515; DMZ rule
     *Pass TCP WEB01 → WAZUH01 port WAZUH_AGENT, log*, description "WEB01 → WAZUH01 Wazuh agent", directly
     below "WEB01 → SIEM01 Splunk UF" and above the block rules; config backup first.
   - WAZUH01: `ufw allow from 192.168.60.10 to any port 1514,1515 proto tcp`.
   - WEB01 has no internet: `apt-get download wazuh-agent=4.14.11-1` on WAZUH01, SHA256 compared with the apt index
     (`af1dd6e8…e89d`), copied via the host, installed with `dpkg -i`, held.
   - Result: **002 web01 Active** (`Valid key received`, `Connected to the server ([192.168.70.20]:1514/tcp)`).

- **Problem met (GW01):** the rule compiled (`pfctl -sr` showed both ports) but traffic hit
  *Deny DMZ → private nets*. `pfctl -t WAZUH01 -T show` was **empty**; the alias page showed `Loaded# 0` and a
  pending **Apply**. The alias was saved but not applied — the rules page's Apply loads rules, not alias tables.
  Applying the aliases filled the table and enrollment succeeded at once.
  **Lesson:** after a new alias, check `pfctl -t <alias> -T show`; `Loaded# 0` means an empty table, and a rule
  with an empty table never matches.
- **End-to-end test (host PowerShell):** `1..3 | % { ssh -o BatchMode=yes sf-test-wazuh@<target> exit }` against
  192.168.70.10 and 192.168.60.10 → Splunk
  `index=wazuh agent.name=<name> rule.id=5710 | table _time agent.name rule.id rule.level data.srcip`
  → 6 events each, level 5, `srcip` 192.168.90.1.
- **Rollback:** agent: `apt-mark unhold wazuh-agent && apt purge wazuh-agent`; manager: `manage_agents -r <id>`;
  GW01: disable the rule (or restore the backup), ufw `delete` the rule.

## Step 6: Clock check

- **Why:** the first E2E test showed lag from −0.7 s to 2.3 s; a negative lag can mean the sender's clock is ahead.
- **Check (WAZUH01 and SIEM01):** `timedatectl` + `timedatectl timesync-status` → both synchronized to
  `ntp.ubuntu.com`, offsets −1.4 ms and +9.8 ms.
- **Conclusion:** clocks are fine. The sub-second negative lag is most likely because `_indextime` is stored in
  whole seconds while `_time` keeps milliseconds (hypothesis, not proven).

## Step 7: GW01 agent (`os-wazuh-agent`)

- **Goal:** the gateway's own security events (GUI / console logins, config changes, SSH, file integrity, SCA,
  rootcheck) reach Splunk through Wazuh, without giving Wazuh control over the firewall.
- **Principle:** an agent on the firewall must be read-only. Anything that lets the manager run commands
  on GW01 (active response, remote commands) is a path from a compromised WAZUH01 to root on the gateway.

1. **Version:** repo offers `os-wazuh-agent 1.3_3` with `wazuh-agent 4.14.11` (= manager). OPNsense refused the
   plugin until the base was current → owner-approved update **26.7.10p2 → 26.7.11p1** (FreeBSD 15.1-RELEASE-p8,
   kernel security advisories), reboot. Afterwards: 102 pf rules, alias tables filled, 6514 / 9997 flows back.
2. **WAZUH01 ufw:** `allow from 192.168.70.254 to any port 1514,1515 proto tcp` (GW01 talks from its SERVERS
   address). No GW01 rule needed: traffic from the firewall itself is passed by the automatic outbound rule.
3. **Plugin settings** (*Services → Wazuh Agent*): manager `192.168.70.20`, TCP 1514, enrollment password from
   the password manager (stored in `config.xml` → GW01 backups now hold a secret; they stay outside Git),
   applications `audit`. **Off:** intrusion detection events, logcollector remote commands, active response,
   Wazuh remote commands. **On:** SCA, system inventory, FIM. Result: **003 `gw01.sf.home.arpa` Active**.
4. **Finding: SSH failures did not alert.** The plugin's syslog-ng filter is only `program("audit")`; OpenSSH 10
   logs as `sshd-session`, which OPNsense files into its audit *log* but which the plugin filter skips, so
   `/var/ossec/logs/opnsense_syslog.log` never got the lines. `wazuh-logtest` proved the manager side
   (`sshd` decoder, rule 5710). **Fix:** extra file
   `/usr/local/etc/syslog-ng.conf.d/syslog-ng-sf-wazuh-sshd.conf` (copy in
   [infrastructure/gw01/](../../infrastructure/gw01/syslog-ng/syslog-ng-sf-wazuh-sshd.conf)) sending
   `program("^sshd")` to the plugin's destination; `syslog-ng --syntax-only` → `configctl syslog restart`; the file
   survived the restart. It is **not** part of `config.xml` → not in GW01 backups, lost on reinstall: re-apply from Git.
5. **E2E:** three SSH attempts as a non-existent user to 192.168.90.254 → 6 × rule 5710 for agent 003 in Splunk.
6. **Rootcheck noise:** 8 × rule 510 "Files hidden inside directory '/boot/efi…'. Link count does not match" —
   `/boot/efi` is FAT, which has no hard links. Manager rule 100100 (level 0, `if_sid 510`, match `/boot/efi`) in
   `local_rules.xml` ([copy](../../infrastructure/wazuh01/ossec/rules/local_rules.sf.xml)); `wazuh-analysisd -t` OK.
   Agent restart → rootcheck scan 16:04:14–16:04:25 → only rules 503 / 506 in Splunk, no 510.
   Caveat: the manager may also suppress repeated rootcheck events; the next scheduled scan confirms.
   **Correction 2026-12-14:** an "overnight, no 510" check was first read as confirmation, but the lab was
   powered off and the manager was down (step 9) — no scan had run. Still PENDING.

- **Rollback:** remove the plugin (*System → Firmware → Plugins*), `manage_agents -r 003`, `ufw delete` rule 4,
  remove the extra syslog-ng file + `configctl syslog restart`, restore `~/local_rules.xml.bak`;
  snapshot `GW01-pre-wazuh-agent` for the firmware update.

## Step 8: sf-edge01 agent over WireGuard

- **Goal:** the cloud edge reports to WAZUH01 without publishing any lab port ([ADR-0014](../adr/ADR-0014-wireguard-gw01-edge-tunnel.md)).
- **Principle:** the lab dials out, never the other way; each side can reach only what it needs (AllowedIPs +
  one firewall rule); private keys never leave their host.

| # | Where | Action | Check |
|---|---|---|---|
| E0 | host, OCI, edge | Home public IP = source of the SSH NSG rule; edge `aarch64`, iptables INPUT ends with `REJECT`, 51820 free | read-only |
| E1 | sf-edge01 | `wireguard-tools`; `umask 077; wg genkey > /etc/wireguard/edge.key; wg pubkey …` | `edge.key` 600 root |
| E2 | GW01 GUI | config backup; *VPN → WireGuard → Instances* `wg-edge`, keys by the gear button, port 51820, `10.200.0.1/30` | first try left the private key empty → cancel, reload, regenerate, check both fields before Save |
| E3 | sf-edge01 | `wg0.conf` ([copy](../../infrastructure/sf-edge01/wireguard/wg0.conf)), `iptables -I INPUT 5 -p udp --dport 51820 -j ACCEPT`, `netfilter-persistent save`, `systemctl enable --now wg-quick@wg0` | `wg show` key = `edge.pub`; routes `10.200.0.0/30` and `192.168.70.20` via `wg0` |
| E4 | OCI | NSG `sf-nsg-wg`: ingress, stateful, UDP 51820 from `<HOME_PUBLIC_IP>/32`; attached to the edge VNIC next to `sf-nsg-ssh` | Review screenshot before Create |
| E5 | GW01 + WAZUH01 | alias `EDGE01_WG` = 10.200.0.2 (applied); peer `sf-edge01` (endpoint `<EDGE_PUBLIC_IP>:51820`, allowed `10.200.0.2/32`, keepalive 25); Enable WireGuard; *WireGuard (Group)* rule pass TCP `EDGE01_WG → WAZUH01 : WAZUH_AGENT`, **log**; WAZUH01 `ufw allow from 10.200.0.2 … 1514,1515` | `pfctl -t EDGE01_WG -T show`; `pfctl -sr` shows the rule |
| E6 | sf-edge01 | `wg show wg0 latest-handshakes`; `nc -zv 192.168.70.20 1515`; `nc 192.168.70.10 9997` | handshake; 1515 open; SIEM01 timeout (not in AllowedIPs); ping to 10.200.0.1 blocked by default deny (logged) |
| E7 | sf-edge01 | Wazuh repo (fingerprint `0DCF … 2911 1145`), `wazuh-agent=4.14.11-1` arm64, hold, `authd.pass` via `read -rsp`, enable | `Valid key received`, `Connected … 1514`; `004 sf-edge01 Active` |

- **E2E:** three SSH attempts as a non-existent user from the host to the edge's public IP → 6 × rule 5710
  (`location: journald`) for agent `sf-edge01`. First SCA run: CIS Ubuntu 24.04 score 50 % (hardening candidate).
- **Found during E6:** `nc` to 1515 returned **Connection refused**, not a timeout. `tcpdump` on WAZUH01 showed
  SYN in, RST out → nothing listening → step 9. (A refused connection means the path works and the far end
  answered; a firewall drop would time out.)
- **Found after E7:** the WireGuard rule had been saved **without Log** (`pfctl -sr` had no `log`), so Live View
  showed only the SERVERS-side pass. Log ticked afterwards.
- **Rollback:** disable WireGuard + Apply, delete peer/instance/rule/alias; detach and delete `sf-nsg-wg`;
  edge: `systemctl disable --now wg-quick@wg0`, restore `/etc/iptables/rules.v4.bak`, `netfilter-persistent reload`;
  agent: `apt-mark unhold wazuh-agent && apt purge wazuh-agent`, `manage_agents -r 004`; WAZUH01 `ufw delete` rule 5.

## Step 9: Incident — manager down after boot (2026-12-14)

- **Symptom:** edge enrollment refused; `systemctl status wazuh-manager` → `failed (Result: timeout)` since
  09:44:30, i.e. ~68 s after the start began at boot; leftover `wazuh-control` / `wazuh-logtest` processes.
- **Impact:** no manager from 09:44 to 12:11 UTC (agents buffer locally, limited). No crash, no OOM, disk 53 %.
- **Cause:** start under host I/O contention (all lab VMs booting from the HDD) exceeded the unit's start timeout;
  `analysisd` rule loading alone took ~50 s.
- **Fix:** drop-in `/etc/systemd/system/wazuh-manager.service.d/10-sf-timeout.conf` `TimeoutStartSec=300`
  ([copy](../../infrastructure/wazuh01/systemd/10-sf-timeout.conf)); restart took 25 s idle; 1514/1515 listening;
  agents 001/003 Active (002 off with WEB01).
- **Gap:** nothing alerted on "manager down". Closed by SF-WAZUH-001 (step 11).

## Step 10: Confirm rule 100100 with the manager up (2026-12-14)

- **Goal:** prove the `/boot/efi` false positive is silenced on a real scan, not just that the rule loads.
- **Principle:** the 12-13 overnight "no 510" was void (lab off, manager down). A negative result counts only with a
  positive control in the same window.
- **Command:** WAZUH01 `systemctl is-active wazuh-manager; agent_control -l`; GW01 `service wazuh-agent restart; sleep 120;
  grep rootcheck ossec.log`; Splunk `index=wazuh agent.id=003 earliest=-10m | stats count by rule.id rule.description`.
- **Result:** manager `active`, 001/003/004 Active (002 off with WEB01). GW01 rootcheck scan 12:48:23–12:48:33.
  Splunk: only 506 (stopped) and 503 (started) = positive control, **no 510**. VERIFIED.
- **Caveat:** manager-side rootcheck de-duplication is not ruled out; the earlier scans produced the eight 510s, so
  the rule is the most likely reason.

## Step 11: Splunk alert SF-WAZUH-001 "Wazuh index silent" (2026-12-14)

- **Goal:** know within an hour when the manager is down or the UF stops (gap from step 9).
- **Principle:** silence is the *absence* of events. A normal search returns zero rows and never triggers, so the
  count is reduced to one row and kept only when `count=0`. `tstats` reads indexed fields only (cheap).
- **SPL:** [SF-WAZUH-001](../../detection/splunk/SF-WAZUH-001-wazuh-index-silent.spl) — `| tstats count where index=wazuh | where count=0`.
- **Alert settings:** Scheduled, cron `*/15 * * * *`, range `-60m` → `now`, trigger *Number of results > 0*, once,
  throttle 2 h, *Add to Triggered Alerts*, severity High, private (admin, Search & Reporting).
- **Verification:**
  1. Positive control in search: same SPL on `source=sf_test_yok` → 1 row `count=0`; real SPL → 0 rows (402 events in 60 min).
  2. `| rest /servicesNS/-/-/saved/searches` → `*/15 * * * *`, `-60m`, scheduled, `number of events`, `greater than`, `0`,
     suppress `1`, `2h`, severity `4`.
  3. End to end: clone `SF-WAZUH-001-TEST` (`source=sf_test_yok`, cron `*/2`, no throttle) → **Triggered Alerts
     2026-12-14 13:02:00 UTC, High**; clone deleted.
- **Known limits:** does not fire when SIEM01 itself is down; does not see one silent agent while others send
  (agent-level: rule 504 / `agent_control` Disconnected — future rule). The live saved search also has `earliest=-60m`
  inline (same as the alert range; Git copy has none).
- **Rollback:** Settings → Searches, reports, and alerts → SF-WAZUH-001 → Disable / Delete.

## Step 12: sf-edge01 reboot and CIS hardening (2026-12-14)

Decision and exceptions: [ADR-0015](../adr/ADR-0015-edge-cis-baseline-and-exceptions.md); files and score history:
[infrastructure/sf-edge01/cis/](../../infrastructure/sf-edge01/cis/README.md).

### 12a Controlled reboot

- **Goal:** clear the restarts needrestart deferred (dbus, logind, getty, unattended-upgrades) and prove persistence.
- **Result (booted ~15:40):** kernel `7.0.0-1020-oracle`, 0 failed units; `wg-quick@wg0`, `wazuh-agent`,
  `netfilter-persistent` active; handshake fresh; iptables 51820 ACCEPT present; `NEEDRESTART-KSTA: 1`, no service
  lines; agent `Connected` 15:40:03, `004 Active`. GW01 Live View: `wg0` in-pass with label
  "sf-edge01 → WAZUH01 Wazuh agent" (the Log fix from step 8 works). VERIFIED.

### 12b Triage

Splunk `index=wazuh agent.id=004 rule.id=19007 | dedup data.sca.check.id` → 118 failed checks, exported to CSV and
classified: batch 1 low risk (32), batch 2 sshd (9), batch 3 needs inspection (26), documented exceptions (50).
Nothing was changed before a read-only pre-check (installed packages, user crontabs, loaded modules, `/dev/shm`, sshd).

### 12c Batch 1 (low risk)

- **Principle:** one script, backup first, `set -e`, every new file named `60-sf-*`; sudoers only after `visudo -c`
  (no root password on OCI: broken sudo means console recovery).
- **Script:** [sf-cis-b1.sh](../../infrastructure/sf-edge01/cis/sf-cis-b1.sh) (`bash -n` first).
- **Pre-check findings:** `rpcbind` was **active** (unreachable from outside thanks to iptables + NSG — defense in
  depth), `apport` active, no user crontabs, none of dccp/tipc/rds/sctp loaded, `/dev/shm` lacked `noexec`.
- **Correction (found 18:28):** the telnet/ftp purge was **skipped** — apt wanted 5 packages (also the metapackage
  `ubuntu-standard`), the `n -eq 4` guard worked, but `| tail -n 15` hid its message and the verification had no `dpkg`
  check. Purged for real in 12g (3e).
- **Verification:** `rp_filter 1`, `accept_redirects 0`, `suid_dumpable 0`; `/dev/shm` `nosuid,nodev,noexec`;
  rpcbind.socket / rsync `masked`, apport `disabled`; WireGuard handshake fresh; `sudo -k; sudo true` OK and
  `/var/log/sudo.log` written. SCA 16:00: **60 %** (144/93).

### 12d Post-reboot SCA artefact

- 15:40 scan (right after boot) scored **46 %**: 9 sshd checks went passed → failed, none of them touched.
- Cause: sshd is socket-activated; `/run/sshd` was created at the first login (15:48), after the scan (15:40:10), so
  the SCA command `sshd -T` failed. At 16:00 all 9 returned to passed (rule 19010).
- Worse: the negative check 35654 ("no weak MACs") **falsely passed** on the empty output.
- Fix: `/etc/tmpfiles.d/60-sf-sshd.conf` (`d /run/sshd 0755 root root -`) in batch 2.

### 12e Batch 2 (sshd)

- **Principle:** SSH is the only access path: backup, `ERR` trap restores the files, `sshd -t` gates the reload,
  the old session stays open until a **new** session works.
- **Why 35659 failed** although `sshd -T` said `permitrootlogin no`: the check also greps the **main**
  `/etc/ssh/sshd_config`; ours was only in the drop-in → line added to the main file.
- **Script:** [sf-cis-b2.sh](../../infrastructure/sf-edge01/cis/sf-cis-b2.sh); drop-in
  [20-sf-cis.sshd.conf](../../infrastructure/sf-edge01/cis/20-sf-cis.sshd.conf).
- **Verification:** `sshd -T` shows all 9 values; new session from the host shows the banner and works; SCA 17:49:
  **64 %** (153/84), as predicted.
- **Rollback:** from the old session, restore `/root/sf-cis-b2-backup/sshd_config`, delete `20-sf-cis.conf`,
  `sshd -t && systemctl reload ssh`.

### 12f Batch 3 — inspection

Read-only first: kernel cmdline, `/etc/default/grub` vs Oracle `grub.d` (only `_DEFAULT` set there), accounts
(`ubuntu` `!`, `root` `*`, sudo `NOPASSWD`), PAM stack, su, rsyslog, log file modes, the exact SCA check text.
Findings: 35509 needs `fat` blocked (vfat `/boot/efi`) and 35539 needs every AppArmor profile enforcing → exceptions.

### 12g Batch 3 — applied (scripts [b3a–b3e](../../infrastructure/sf-edge01/cis/README.md))

| Sub-batch | Content | Proof | SCA after |
|---|---|---|---|
| 3a | rsyslog `$FileCreateMode` drop-in, NTP drop-in, apparmor-utils, su → `pam_wheel group=sugroup`, 42 log files `g-wx,o-rwx`, sysstat `UMASK=0027` | `su` → **"Permission denied"** (PAM_PERM_DENIED from pam_wheel; a password failure says "Authentication failure"); `sudo` OK | 65 % |
| 3b | PAM via `pam-auth-update` profiles: faillock / faillock_notify / pwhistory / pwquality, `nullok` removed | Root shell kept open; stack printed; **new** SSH session + `sudo -n true` OK; `faillock` empty | 69 % |
| 3c | `NTP=` in the main `timesyncd.conf`, auditd + audispd-plugins, `GRUB_CMDLINE_LINUX="apparmor=1 security=apparmor audit=1 audit_backlog_limit=8192"`, reboot | `grub.cfg`: 5 `linux` lines carry the parameters **before** reboot (my first count said 0: TAB vs space in my regex → reboot held until proven); after boot: cmdline, `auditctl -s` enabled 1 / backlog 8192, no failed units, WireGuard, `/run/sshd` created at boot (18:08, before login 18:09) | 66 % (total 237 → 268) |
| 3d | acl, `space_left_action = email`, [50-sf-cis.rules](../../infrastructure/sf-edge01/cis/50-sf-cis.rules) (53 rules, arm64-adapted), then `-e 2` | `in file: 53 loaded: 53`, `enabled 2`, `lost 0`, `augenrules --check` No change | 72 % |
| 3f | pwquality values in the **main** `pwquality.conf` (+`enforce_for_root`); audit files 640 (`sudo sh -c` for the glob, lesson 5 again) | 7 checks failed → passed | 74 % |
| 3e | `cron.allow` root:root, `umask 0027` in `.bashrc` **and** `.bash_profile`, journald values in the main file, pwhistory `required`; telnet/ftp purged interactively (+ `ubuntu-standard`), no autoremove orphans | `dpkg-query`: none installed; 6 checks passed **but** 35687–35689 regressed | 75 % |
| 3e′ | pwhistory back to `requisite` | Check text: 35675 wants `required`, 35687 wants `requisite` on the same line → policy contradiction | 76 % (expected) |

- **Result:** 50 % → **76 %**; the 63 remaining failures are the exception table in ADR-0015 (incl. 4 Wazuh policy
  defects: 35664, 35675, 35722, 35755; and 3 arm64 limits: 35736, 35738, 35748).
- **Rollback:** see [infrastructure/sf-edge01/cis/README.md](../../infrastructure/sf-edge01/cis/README.md#rollback).

## Lessons

1. Guard process names exactly (`-Name vmware,vmware-vmx`), not with a wildcard.
2. If the lab is unreachable from the host, check the VMnet host adapters before anything else.
3. Never run a long `apt` over plain SSH on a fresh VM while `unattended-upgrades` may be running.
4. `dpkg --audit` returns 0 even with problems: test its output, not its exit code.
5. `sudo` + glob in a 700 directory → `sudo sh -c`.
6. The offline CA works for routine signing; the BitLocker drive must be unlocked first.
7. A secret printed in a block whose output gets pasted is a leaked secret → rotate, and show secrets only on the console.
8. An OPNsense alias must be *applied* on the Aliases page; verify the pf table, not just the rule.
9. Wazuh repo key expires 2027-05-15.
10. A vendor plugin's log filter may lag behind upstream renames (`sshd` → `sshd-session`): prove the alert end to end, not just the agent status.
11. On a firewall agent, switch off every manager-to-agent command path.
12. A Splunk time window that is too short makes "0 results" look like proof; anchor the window on the event you expect.
13. "Nothing bad happened overnight" is only evidence if the sensor was running overnight — check the pipeline's heartbeat first.
14. `Connection refused` vs timeout tells you which side answered; tcpdump on the target settles it.
15. Long-starting daemons need a start timeout that fits the slowest boot, not the idle case.
16. In OPNsense, Log is per rule: verify with `pfctl -sr` (`pass in log …`).
17. A silence alert needs a positive test: point a copy at data that cannot exist and watch it fire.
18. A compliance scanner that cannot run its command reports *failed* — and a negative check can report *passed*.
    Read a score change together with the checks that changed, especially right after a reboot.
19. Read the check, not just the title: CIS 35659 wants the setting in the main `sshd_config`, not only in a drop-in.
20. Never `tail` the output of a script with guards: the guard's own message is what gets cut. Verify the end state
    (`dpkg-query`), not the script's exit.
21. Compliance checks often read only the **main** config file (sshd 35659, timesyncd 35588, pwquality, journald 35708).
22. A policy can contradict itself (35675 vs 35687) or be inverted (35755): prove it with the check text, keep the
    setting that matches the benchmark, document the exception.
23. A score is passed / (passed + failed): adding a package can add checks and lower the score. Report `total_checks`.
24. Gate an irreversible step (reboot after a GRUB change) on a positive check; when the check says 0, stop and look.
