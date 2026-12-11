# SF-03 Runbook: SIEM01 (Ubuntu 24.04) with Splunk Enterprise

_All steps below were performed and **VERIFIED on 2026-12-06 (UTC)** unless marked otherwise._
Host: Windows 11 Pro, VMware Workstation Pro 26.x. SIEM decision: [ADR-0007](../adr/ADR-0007-splunk-centric-siem.md).
Network: [ADR-0004](../adr/ADR-0004-lab-network-segmentation.md), firewall policy [ADR-0006](../adr/ADR-0006-lab-segment-firewall-policy.md),
DNS incident and fix: [ADR-0008](../adr/ADR-0008-gw01-dns-over-tls.md). Gateway: [GW01 runbook](SF-02-gw01-opnsense.md).

Each step: **goal → principle → command → expected → verification → rollback** (+ problems met / lessons).

## Result at a glance

| Item | Value | State |
|---|---|---|
| VM | `<LAB_SSD>\SentinelForge\VMs\SIEM01` (SSD, ADR-0001), 4 vCPU, 8 GB, 80 GB, UEFI, 1 × vmxnet3 on VMnet2 | VERIFIED |
| OS | Ubuntu 24.04.5 LTS server, kernel 6.8.0-155-generic, LVM `/` 77 GB, 0 upgradable | VERIFIED |
| Network | `ens160` 192.168.70.10/24, gateway + DNS 192.168.70.254 (GW01) | VERIFIED |
| SSH | user `sfadmin`, key `sf-siem01` only, no root, no password; host key ED25519 `SHA256:N1BP9IZGDjLWjM5vPAECKb8qH9UBqQHP+QGbxMoqrxs` | VERIFIED |
| Firewall from SERVERS | ADR-0006 rules 1–5 proven with live traffic + GW01 log | VERIFIED |
| Splunk | Enterprise **10.6.2.5** (build `b07ce3b48d58`), `/opt/splunk`, user `splunk`, `Splunkd.service` (systemd) enabled | VERIFIED |
| License | Developer Personal, 10,240 MB/day, Enterprise group, valid until 2027-06-04 | VERIFIED |
| Splunk Web | `https://192.168.70.10:8000`, cert SHA256 `3B:BF:FE:7D:…:0F:19:B1:10`; HTTP refused | VERIFIED |
| Snapshots | `SIEM01-base-install` (before updates), `SIEM01-pre-splunk` (before Splunk) | VERIFIED |

---

## Step 1: Verify the Ubuntu installer image (signature, not just hash)

- **Goal:** prove the ISO is the one Canonical published.
- **Principle:** a SHA256 only proves integrity against the checksum file; the **GPG signature** on `SHA256SUMS`
  proves the checksum file came from Canonical. The signing key's fingerprint is compared with the value Ubuntu
  publishes on its verification tutorial page.
- **Problems met:** Git-for-Windows `gpg` failed (`keyboxd` error); WSL is broken (its distro disk file is missing,
  `ERROR_PATH_NOT_FOUND`). **Workaround:** verify on the cloud edge `sf-edge01` — also an **independent network path**
  (OCI, not the home ISP), which strengthens the check.
- **Commands (on sf-edge01):**

  ```bash
  mkdir -p ~/ubuntu-verify && cd ~/ubuntu-verify
  wget https://releases.ubuntu.com/24.04.5/SHA256SUMS https://releases.ubuntu.com/24.04.5/SHA256SUMS.gpg
  gpg --keyserver hkps://keyserver.ubuntu.com --recv-keys 843938DF228D22F7B3742BC0D94AA3F0EFE21092
  gpg --verify SHA256SUMS.gpg SHA256SUMS
  grep live-server-amd64 SHA256SUMS
  ```

  **On the host:**

  ```powershell
  (Get-FileHash <LAB_HDD>\SentinelForge\ISO\ubuntu\ubuntu-24.04.5-live-server-amd64.iso -Algorithm SHA256).Hash
  ```

- **Expected / verified:** `Good signature from "Ubuntu CD Image Automatic Signing Key (2012) <…>"`, primary key
  fingerprint **`8439 38DF 228D 22F7 B374 2BC0 D94A A3F0 EFE2 1092`**; ISO SHA256 `97f3d7ff…88f85a7` equals the
  `SHA256SUMS` line. (A "not certified with a trusted signature" warning is normal: the key is not in a local web of
  trust; the fingerprint comparison replaces that.)
- **Rollback:** none needed (read-only); delete files.

## Step 2: Create the VM

- **Goal:** VM `SIEM01` on the SSD (ADR-0001: SIEM01 and DC01 on SSD), sized per ADR-0007.
- **Wizard:** *Custom* → **install OS later** → Ubuntu 64-bit → 4 vCPU → 8192 MB → network **Custom: VMnet2** →
  80 GB single file → remove USB, sound, printer.
- **Problem met:** going **Back** in the wizard silently reset the network to **NAT** and the CD setting.
  **Lesson:** always check the **summary page** before *Finish*.
- **Rollback:** *Manage → Delete from disk*.

## Step 3: Fix the `.vmx` (paravirtual NIC, UEFI)

- **Goal / principle:** same as GW01 (runbook step 2): `vmxnet3` NIC and UEFI firmware; the wizard produced `e1000`.
- **Change (Workstation closed):** copy `SIEM01.vmx` → `SIEM01.vmx.bak`, then

  ```text
  firmware = "efi"
  ethernet0.virtualDev = "vmxnet3"
  ethernet0.connectionType = "custom"
  ethernet0.vnet = "VMnet2"
  ```

  and attach the verified ISO.
- **Verification:** the installer sees `ens160` (vmxnet3 naming); VM settings show VMnet2.
- **Rollback:** restore `SIEM01.vmx.bak`.

## Step 4: Install Ubuntu Server

- **Settings:** static `192.168.70.10/24`, gateway `192.168.70.254`, DNS `192.168.70.254`;
  LVM using the **whole disk** (resize the default `ubuntu-lv` to max — the installer leaves half unused by default);
  user **`sfadmin`**; **OpenSSH server** installed.
- **Verified (15:04Z):** Ubuntu 24.04.5, kernel 6.8.0-155-generic, `ens160` 192.168.70.10, `/` 77 GB.
  The installer's mirror test passed → first live proof of ADR-0006 rule 1 (DNS to GW01) and rule 5 (egress).
- **Rollback:** delete the VM.

## Step 5: Host route to the lab segments (approved)

- **Goal:** the host (only on VMnet4 as `192.168.90.1`) reaches SERVERS / CLIENTS through GW01 for SSH and Splunk Web.
- **Principle:** the host has no adapter on VMnet2/3 (ADR-0004), so it needs a route via GW01's management address.
  Traffic enters GW01 on LAN (management, default allow); replies from SIEM01 are **state-matched**, so ADR-0006
  rule 4 (lab → private nets) does not block them. `-p` makes the route persistent.
- **Command (PowerShell as Administrator):**

  ```powershell
  route -p add 192.168.70.0 mask 255.255.255.0 192.168.90.254
  route -p add 192.168.80.0 mask 255.255.255.0 192.168.90.254
  Test-NetConnection 192.168.70.10 -Port 22
  ```

- **Verified:** `TcpTestSucceeded : True`, `SourceAddress 192.168.90.1` (VMnet4).
- **Rollback:** `route delete 192.168.70.0` and `route delete 192.168.80.0`.

## Step 6: SSH: key, host key (TOFU), hardening

- **Key (host):** one key per system, with passphrase:

  ```powershell
  ssh-keygen -t ed25519 -f "$env:USERPROFILE\.ssh\sf-siem01" -C "sf-siem01"
  ```

  public key copied to `~sfadmin/.ssh/authorized_keys`.
- **Host key, out of band (principle: never verify a host key over the connection it protects):** on the VM console

  ```bash
  ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
  ```

  **Verified:** console = SSH client prompt = `ED25519 SHA256:N1BP9IZGDjLWjM5vPAECKb8qH9UBqQHP+QGbxMoqrxs`, checked
  **before** typing `yes` (trust on first use done right).
- **Hardening:** `/etc/ssh/sshd_config.d/10-sentinel-forge.conf`

  ```text
  PasswordAuthentication no
  KbdInteractiveAuthentication no
  PermitRootLogin no
  X11Forwarding no
  MaxAuthTries 3
  ```

  then `sudo sshd -t && sudo systemctl reload ssh` (keep the existing session open until a new login works).
- **Verification:** `sudo sshd -T | grep -Ei 'passwordauth|kbdinteractive|permitroot|x11forw|maxauthtries'` shows the
  five values (15:09Z). **Negative test:**

  ```powershell
  ssh -o PubkeyAuthentication=no sfadmin@192.168.70.10
  ```

  → `Permission denied (publickey).` — password login is really off.
- **Rollback:** delete the drop-in file, `systemctl reload ssh` (console access always remains).

## Step 7: Snapshot, full upgrade, reboot (approved)

- **Rollback point:** VM powered off → snapshot **`SIEM01-base-install`** (15:09Z, before updates).
- **Commands:**

  ```bash
  sudo apt update && sudo apt full-upgrade
  sudo reboot
  uname -r; systemctl --failed; apt list --upgradable 2>/dev/null | tail -n +2 | wc -l
  ```

- **Verified:** 36 packages upgraded (systemd, apparmor, netplan, snapd …), kernel unchanged, deferred restarts of
  dbus/logind → reboot. After reboot (15:35Z): `6.8.0-155-generic`, **0 failed units**, **0 upgradable**.
- **Problem met:** the first run over SSH hit `Temporary failure in name resolution`; a rerun on the console worked.
  This was the first sign of the DNS problem solved in step 9.
- **Rollback:** revert to the snapshot.

## Step 8: Live firewall test from SERVERS (closes GW01 runbook step 13)

- **Goal:** prove ADR-0006 with real packets, not only the compiled rules.
- **Principle:** a blocked TCP connection shows as a **timeout** (pf `block drop` sends nothing back); a pass shows
  as open. Every block must also appear in GW01's log with the rule's description.
- **Commands (SIEM01 console):**

  ```bash
  t() { timeout 3 bash -c "</dev/tcp/$1/$2" 2>/dev/null && echo "$1:$2 OPEN" || echo "$1:$2 BLOCKED/timeout"; }
  t 192.168.70.254 53; t 192.168.70.254 443; t 192.168.90.254 443; t 192.168.90.254 22
  t <HOME_LAN>.1 80; t 1.1.1.1 443; ping -c 2 192.168.70.254
  ```

- **Verified (15:57Z):**

  | Test | Result | Rule |
  |---|---|---|
  | 192.168.70.254:53 | OPEN | 1 DNS to GW01 |
  | ping 192.168.70.254 | reply | 2 Ping gateway |
  | 192.168.70.254:443, 192.168.90.254:443, 192.168.90.254:22 | blocked (timeout) | 3 Deny lab → GW01 mgmt |
  | `<HOME_LAN>`.1:80 | blocked (timeout) | 4 Deny lab → private nets |
  | 1.1.1.1:443 | OPEN | 5 Internet egress |

- **Log proof (16:01Z):** *Firewall → Log Files → Live View* shows the blocks with labels **"Deny lab → GW01 mgmt"**
  (.70.254:443, .90.254:443, .90.254:22) and **"Deny lab → private nets"** (`<HOME_LAN>`.1:80).
- **Lesson:** a PowerShell → `ssh` one-liner with a bash loop in single quotes got mangled (`$t` expanded/stripped);
  it produced port-0 packets that hit the default deny rule. Run multi-line bash **on the console** or as a script file.
- **Still PENDING:** anti-spoofing test and per-segment egress split (needs a VM on CLIENTS; see STATUS).

## Step 9: DNS incident (summary — full record in ADR-0008)

- **Symptom:** intermittent `Temporary failure in name resolution`; Splunk download produced a 0-byte file that
  failed the SHA512 check.
- **Root cause:** UDP/53 is transparently intercepted upstream (a non-existent TEST-NET-1 address answered over UDP);
  DNSSEC records are stripped → Unbound (DNSSEC on) returns SERVFAIL.
- **Fix (approved):** Unbound DNS over TLS to Quad9 (`9.9.9.9`, `149.112.112.112`, port 853, `dns.quad9.net`),
  DNSSEC kept. **Verified 18:33Z:** `ad` flag, `dnssec-failed.org` SERVFAIL, only TCP/853 on the WAN.
- **Rollback:** *Services → Unbound DNS → DNS over TLS* → remove the two servers → Apply (returns to recursion, and
  the SERVFAILs).

## Step 10: Download and verify the Splunk package

- **Goal:** install only a package whose hash matches the vendor's value.
- **Principle:** the expected SHA512 is taken from the **Splunk download page** in the host browser (a different
  channel from the VM's `wget`). `sha512sum -c` compares mechanically — no eyeballing.
- **Commands (SIEM01):**

  ```bash
  mkdir -p ~/splunk-pkg && cd ~/splunk-pkg
  wget -O splunk-10.6.2.5-b07ce3b48d58-linux-amd64.deb "<URL from the Splunk download page>"
  echo "d51b1e37424f6fa792be950e6bc30c86709610f71268a788e6e685e30a9b6f6062f97afe100a87c8e2b24fe3552e1f9d86204ad6472c6f507217ab855913aa78  splunk-10.6.2.5-b07ce3b48d58-linux-amd64.deb" > splunk.sha512
  sha512sum -c splunk.sha512
  ```

- **Expected / verified:** `splunk-10.6.2.5-b07ce3b48d58-linux-amd64.deb: OK`.
  (Before the DNS fix the same check correctly reported `FAILED` for the 0-byte file.)
- **Rollback:** delete `~/splunk-pkg`.

## Step 11: Install Splunk and run it as a systemd service

- **Rollback point first:** snapshot **`SIEM01-pre-splunk`** (18:36Z).
- **Principle:** Splunk must run as an unprivileged user, not root; the first admin password is given through
  `user-seed.conf`, typed with `read -s` so it never appears in shell history or on screen. Splunk reads and then
  **removes** this file on first start.
- **Commands:**

  ```bash
  sudo dpkg -i ~/splunk-pkg/splunk-10.6.2.5-b07ce3b48d58-linux-amd64.deb
  id splunk
  read -rs -p "Splunk admin password: " SPW; echo
  printf '[user_info]\nUSERNAME = <ADMIN_USER>\nPASSWORD = %s\n' "$SPW" | sudo tee /opt/splunk/etc/system/local/user-seed.conf >/dev/null
  unset SPW
  sudo chown splunk:splunk /opt/splunk/etc/system/local/user-seed.conf
  sudo chmod 600 /opt/splunk/etc/system/local/user-seed.conf
  sudo /opt/splunk/bin/splunk enable boot-start -user splunk -systemd-managed 1 --accept-license --answer-yes --no-prompt
  sudo systemctl start Splunkd
  ```

- **Verification (18:47Z):**

  ```bash
  systemctl is-enabled Splunkd; systemctl is-active Splunkd
  sudo ss -ltnp | grep -E ':8000|:8089|:8191'
  sudo du -sh /opt/splunk
  ls /opt/splunk/etc/system/local/user-seed.conf   # should be gone
  ```

  → `splunk` uid 1001; `enabled` / `active`; listening `0.0.0.0:8000` (web) and `0.0.0.0:8089` (management);
  `/opt/splunk` 4.8 GB; `user-seed.conf` consumed. KV store port 8191 is configured (*Settings → Server settings*);
  confirm it listening once the KV store is used.
- **Rollback:** `sudo systemctl stop Splunkd`, `sudo /opt/splunk/bin/splunk disable boot-start`,
  `sudo dpkg -P splunk` — or revert to `SIEM01-pre-splunk`.

## Step 12: First login and license

- **Login:** host browser → `http://192.168.70.10:8000` (HTTP only for this first login, from the management host).
- **License:** *Settings → Licensing → Add license* → upload the Developer license file (stored outside Git) → restart.
- **Verified (18:57Z):** license group **Enterprise**, Developer Personal License, **10,240 MB/day**, expires
  2027-06-05 06:59 local time (= valid through 2027-06-04), 0 warnings; *About*: 10.6.2.5, build `b07ce3b48d58`.
- **Rollback:** delete the license (falls back to the trial/free license).

## Step 13: HTTPS for Splunk Web (TOFU on the certificate)

- **Goal:** the admin password never crosses the network in clear text.
- **Change:** *Settings → Server settings → General settings → Enable SSL (HTTPS) in Splunk Web = Yes* → restart
  (equivalent: `enableSplunkWebSSL = true` in `web.conf`).
- **Certificate check (console vs browser):**

  ```bash
  sudo openssl x509 -in /opt/splunk/etc/auth/splunkweb/cert.pem -noout -subject -issuer -enddate -fingerprint -sha256
  ```

- **Verified (19:07Z):** CN `siem01`, O `SplunkUser`, issuer `SplunkCommonCA`, expires 2029-12-05, SHA256
  `3B:BF:FE:7D:C5:F2:0F:31:C9:E0:E5:D7:FB:9A:F2:0A:2A:A4:9C:7A:B3:72:C1:1E:5B:91:C9:46:0F:19:B1:10`
  — **identical** in console and browser. Negative test: `http://192.168.70.10:8000` → connection reset.
- **Note:** this is Splunk's default self-signed chain (`SplunkCommonCA` is the same on every install).
  **Replaced 2026-12-11** by a certificate from the name-constrained `SF Lab Web CA` (new SHA256
  `08:8F:E1:DD:…:05:13:DF:17`) — see [SIEM01 transport hardening](SF-04-siem01-transport-hardening.md), step 8.
- **Rollback:** set the option back to *No* → restart.

---

## Next steps (PENDING / PLANNED)

1. Indexes (e.g. `sf_network`, `sf_windows`, `sf_linux`, `sf_wazuh`) with size limits.
2. Receiving on TCP **9997** for Universal Forwarders (+ GW01 firewall exception, CLIENTS → SERVERS, above rule 4).
3. GW01 syslog (filter log, Unbound) → Splunk.
4. WAZUH01 (manager only) → Splunk (ADR-0007).
5. Splunk Web certificate from a lab internal CA.
6. Delete the snapshots once SIEM01 is stable.
