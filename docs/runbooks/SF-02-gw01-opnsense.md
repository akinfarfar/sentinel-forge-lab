# SF-02 Runbook: GW01 lab gateway (OPNsense)

_All steps below were performed and **VERIFIED on 2026-12-06 (UTC)** unless marked otherwise._
Host: Windows 11 Pro, VMware Workstation Pro 26.x. Network design: [ADR-0004](../adr/ADR-0004-lab-network-segmentation.md).
Product decision: [ADR-0005](../adr/ADR-0005-gw01-opnsense.md). Segment firewall policy: [ADR-0006](../adr/ADR-0006-lab-segment-firewall-policy.md). Networks themselves: [SF-02 network runbook](SF-02-vmware-lab-network.md).

## Result at a glance

| Item | Value | State |
|---|---|---|
| Version | OPNsense 26.7.10p2, FreeBSD 15.1-RELEASE-p7, OpenSSL 3.5.10 | VERIFIED |
| Host name | `gw01.sf.home.arpa` | VERIFIED |
| VM | `<LAB_HDD>\SentinelForge\VMs\GW01` (HDD, ADR-0001), 2 vCPU, 3072 MB, 20 GB, UEFI, 4 × vmxnet3 | VERIFIED |
| WAN (vmx0, VMnet8) | DHCP 192.168.124.130/24, gateway 192.168.124.2, IPv6 None | VERIFIED |
| LAN = management (vmx3, VMnet4) | 192.168.90.254/24, anti-lockout rule | VERIFIED |
| OPT1 `SERVERS` (vmx1, VMnet2) | 192.168.70.254/24 static, IPv6 none | VERIFIED |
| OPT2 `CLIENTS` (vmx2, VMnet3) | 192.168.80.254/24 static, IPv6 none | VERIFIED |
| Segment firewall | group `LAB_SEG`, 5 rules (ADR-0006), compiled rules checked with `pfctl -sr` | VERIFIED (live traffic test PENDING) |
| Web GUI | `https://192.168.90.254`, cert SHA256 `69:EB:D3:58:…:5E:86:28` | VERIFIED |
| SSH | user `sfadmin`, key only, LAN only, no root; host key ED25519 `SHA256:b/7C4PnLAjMM+Km9G3JYPaiU1KOChwtCwD9I4e6UEWA` | VERIFIED |

---

## Step 1: Download and verify the installer image

- **Goal:** an installer image that is provably the one the project published.
- **Principle:** a hash proves integrity only if the expected value comes from a source the attacker does not also
  control. Two independent sources (mirror checksum file + release announcement on the forum) raise the bar; a
  signature (`.sig` with the project's public key) would prove origin — **not done**, accepted for a lab (ADR-0005).
- **Problem met:** the website's download selector served the `vga` image although `dvd` was selected.
  **Lesson:** download by explicit file name, e.g. with `curl.exe`, and check the name before hashing.
- **Commands** (explicit file name; any official mirror):

  ```powershell
  Set-Location <LAB_HDD>\SentinelForge\ISO
  curl.exe -LO https://pkg.opnsense.org/releases/26.7/OPNsense-26.7-dvd-amd64.iso.bz2
  (Get-FileHash .\OPNsense-26.7-dvd-amd64.iso.bz2 -Algorithm SHA256).Hash
  ```

- **Verified:** `95cafedda6d5b22ce832e249dc2309110fbee19f813ad78cf28bb3d387186bfb`
  = `pkg.opnsense.org/releases/26.7` checksum file = 26.7 release announcement (forum topic 52375).
- **Extract:** 7-Zip 26.05 → `OPNsense-26.7-dvd-amd64.iso`, **2,101,714,944 bytes**. An older, unverified `.iso`
  from the first download is not used (delete it).
- **Rollback:** delete the files.

## Step 2: Create the VM

- **Goal:** VM `GW01` on the HDD (ADR-0001) with four NICs in the order WAN, servers, clients, management.
- **Wizard:** *Custom* → **"I will install the operating system later"** (if the ISO is attached in the wizard,
  VMware misdetects it as FreeBSD 10) → guest *FreeBSD 15 64-bit* → 2 cores → 2048 MB (raised in Step 3) →
  NAT → SCSI LSI Logic → new 20 GB disk, single file → remove USB controller, sound card, printer.
- **Problem met:** the wizard still produced `e1000` NICs, BIOS firmware and no ISO.
- **Fix (with VMware Workstation closed):** back up `GW01.vmx` to `GW01.vmx.bak`, then set

  ```text
  firmware = "efi"
  ethernet0.virtualDev = "vmxnet3"    # connectionType nat          -> WAN
  ethernet1.virtualDev = "vmxnet3"    # custom, vnet "VMnet2"       -> servers
  ethernet2.virtualDev = "vmxnet3"    # custom, vnet "VMnet3"       -> clients
  ethernet3.virtualDev = "vmxnet3"    # custom, vnet "VMnet4"       -> management
  ide1:0.deviceType = "cdrom-image"
  ide1:0.fileName = "<LAB_HDD>\SentinelForge\ISO\OPNsense-26.7-dvd-amd64.iso"
  ```

- **Principle:** `vmxnet3` is the paravirtual NIC (lower CPU cost, supported by FreeBSD's `vmx` driver);
  UEFI matches current OPNsense images. Editing `.vmx` while Workstation is open is lost when it saves.
- **Rollback:** close Workstation, restore `GW01.vmx.bak`.

## Step 3: Install OPNsense

- **Problem met:** the installer warned that at least 3000 MB RAM is needed → VM RAM raised **2048 → 3072 MB**.
- **Install:** log in as `installer`, choose **ZFS**, **stripe** on `da0` (one virtual disk; boot environments as
  update rollback), set a strong root password (kept in the password manager, never in Git), reboot, detach ISO.

## Step 4: Prove which NIC is which (MAC mapping)

- **Goal:** never assign WAN/LAN by guess.
- **Principle:** VMware gives each `ethernetN` its own MAC (in this VM they increase by `0x0a`); FreeBSD names
  vmxnet3 NICs `vmx0…vmx3`. Comparing MACs in the console with the `.vmx` file proves the mapping.
- **Verified (MACs masked):**

  | FreeBSD | MAC (last octet) | `.vmx` | vmnet | Role |
  |---|---|---|---|---|
  | vmx0 | `…:a9` | ethernet0 | VMnet8 NAT | WAN |
  | vmx1 | `…:b3` | ethernet1 | VMnet2 | OPT1 servers |
  | vmx2 | `…:bd` | ethernet2 | VMnet3 | OPT2 clients |
  | vmx3 | `…:c7` | ethernet3 | VMnet4 | LAN = management |

  Order matched.

## Step 5: Console interface assignment

- **Assign:** WAN = `vmx0`, LAN = `vmx3`, OPT1 = `vmx1`, OPT2 = `vmx2`. No VLANs, no LAGG.
- **Addresses:** WAN DHCP → `192.168.124.130/24`, gateway `192.168.124.2` (VMware NAT). LAN static
  `192.168.90.254/24`, no DHCP server, no upstream gateway. OPT1/OPT2 left unconfigured (PENDING).
- **Why LAN = management:** OPNsense's default **anti-lockout** rule exists only on LAN; putting management there means
  a bad firewall rule cannot cut off GUI/SSH access from the host.
- **Why .254:** the host owns `192.168.90.1` on VMnet4 (ADR-0004); `.254` is the gateway on every segment.
- New self-signed web GUI certificate: declined (default kept; regeneration PENDING).

## Step 6: First web GUI login (trust on first use)

- **Reachability from the host:**

  ```powershell
  Test-NetConnection 192.168.90.254 -Port 443
  ```

  **Verified:** `TcpTestSucceeded : True`, source address `192.168.90.1` (VMnet4).
- **Certificate check:** the console shows the GUI certificate fingerprint; it matched the browser's view:
  SHA256 `69ebd358a2fe0711d6a908c78b171a86a236467025120e0af08e2fe0f85e8628`.
- **Principle:** a self-signed certificate is safe to accept **only** after comparing its fingerprint over a
  second channel (here: the VM console). The browser warning stays because no CA signs it.

## Step 7: Setup wizard

| Setting | Value | Reason |
|---|---|---|
| Hostname / domain | `gw01` / `sf.home.arpa` | `home.arpa` is reserved for home networks (RFC 8375); never resolves on the internet |
| Time zone | `Etc/UTC` | All lab logs in UTC for correlation |
| DNS | Unbound resolver on, **DNSSEC on** | Validated answers for the lab |
| WAN | DHCP; **Block RFC1918** and **Block bogons** on | WAN should never receive private/bogon sources from outside |
| LAN DHCP server | off | Management uses static addresses |
| Multi-WAN, automatic DHCP/DNS registration, IPsec | off | Not needed; DC01 may own DNS/DHCP later |

- **Verified on the dashboard:** name `gw01.sf.home.arpa`, WAN `192.168.124.130/24`, gateway `WAN_DHCP` active,
  LAN `192.168.90.254/24`.

## Step 8: Update to the latest patch release (approved)

- **Goal:** close known vulnerabilities before anything else connects (26.7.10 includes a Dnsmasq CVE fix).
- **Rollback point first:** GW01 powered off → VMware snapshot **`GW01-26.7-fresh-install`**.
- **Update:** *System → Firmware → Updates*: 104 packages, 336 MiB, including base and kernel → reboot.
- **Verified:** OPNsense **26.7.10p2**, FreeBSD **15.1-RELEASE-p7**, OpenSSL **3.5.10**, "packages are up to date";
  gateway active; anti-lockout rule present. Note: Monit 6.1.0 flagged as a possible incompatibility — Monit is unused.
- **Rollback:** revert to the snapshot, or select the previous ZFS boot environment.

## Step 9: WAN IPv6 = None

- **Why:** the lab is IPv4 only; an unused IPv6 path is an unmonitored path.
- **Change:** *Interfaces → WAN* → IPv6 Configuration Type **None** → Save → Apply.
- **Verified:** the `WAN_DHCP6` gateway is gone; only `WAN_DHCP` (192.168.124.2) is listed and active.

## Step 10: SSH access (key only, management only)

- **Key (host):** separate key per system:

  ```powershell
  ssh-keygen -t ed25519 -f "$env:USERPROFILE\.ssh\sf-gw01" -C "sf-gw01"
  ```

  with a passphrase.
- **User:** *System → Access → Users* → `sfadmin`, group `admins`, shell `/bin/sh`, authorized key = `sf-gw01.pub`.
- **Service:** *System → Settings → Administration → Secure Shell*: enabled; root login **off**;
  password login **off**; listen interface **LAN only**; sudo **ask password**.
- **Host key verification (out of band):** read `/conf/sshd/ssh_host_ed25519_key.pub` on the VMware console and
  compare with the fingerprint SSH shows:

  ```text
  ED25519 SHA256:b/7C4PnLAjMM+Km9G3JYPaiU1KOChwtCwD9I4e6UEWA
  ```

  **Lesson:** the key was first accepted without checking; it was verified out of band afterwards and matched.
  Checking a host key *over the same SSH connection* proves nothing, because an impostor would show its own key.
- **Effective config check:**

  ```powershell
  ssh -i "$env:USERPROFILE\.ssh\sf-gw01" -t sfadmin@192.168.90.254 "sudo /usr/local/sbin/sshd -T | grep -Ei 'permitrootlogin|passwordauthentication|listenaddress'"
  ```

  **Verified:** `permitrootlogin no`, `passwordauthentication no`, `listenaddress 192.168.90.254:22` (+ loopback).
- **Lessons:** OPNsense's sshd is `/usr/local/sbin/sshd` with `/usr/local/etc/ssh/sshd_config` (generated — change
  settings in the GUI, not the file); `ssh -t` is needed so `sudo` can ask for the password.
- **Rollback:** disable SSH in the GUI; delete the user.

---

## Step 11: OPT1 → SERVERS, OPT2 → CLIENTS

- **Goal:** give GW01 its `.254` address on the server and client segments (ADR-0004).
- **Change:** *Interfaces → [OPT1]*: enable, description **`SERVERS`**, IPv4 **Static** `192.168.70.254/24`,
  IPv6 **None**, upstream gateway **none**, *Block private networks* **off**, *Block bogon networks* **off** → Save.
  Same for *[OPT2]*: **`CLIENTS`**, `192.168.80.254/24` → Save → **Apply changes**.
- **Principle:** "block private networks" belongs on a WAN; on an internal segment it would block the segment's own
  RFC1918 traffic. No upstream gateway on an internal interface, otherwise OPNsense creates reply-to rules and a
  gateway entry that make it treat the segment like a WAN.
- **Verified:** dashboard *Interfaces*: SERVERS 192.168.70.254/24, CLIENTS 192.168.80.254/24, WAN and LAN unchanged.
- **Rollback:** *Interfaces → SERVERS/CLIENTS* → uncheck *Enable* → Save → Apply.

## Step 12: Segment firewall policy (approved)

- **Goal:** the ADR-0006 policy: DNS and ping to GW01, internet egress; GW01 management, other segments, VMware NAT
  network and home LAN blocked and logged.
- **Objects:**
  - *Firewall → Groups*: **`LAB_SEG`** = SERVERS + CLIENTS.
  - *Firewall → Aliases*: **`RFC1918`** (type Network) = `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`;
    **`GW_MGMT_PORTS`** (type Port) = `22`, `80`, `443`.
- **Rules** (*Firewall → Rules → LAB_SEG*, in this order, then **Apply changes**):

  | # | Action | Proto | Source | Destination | Dst port | Log | Description |
  |---|---|---|---|---|---|---|---|
  | 1 | Pass | TCP/UDP | LAB_SEG net | This Firewall | 53 | – | DNS to GW01 |
  | 2 | Pass | ICMP | LAB_SEG net | This Firewall | – | – | Ping gateway (diag) |
  | 3 | Block | TCP | any | This Firewall | GW_MGMT_PORTS | yes | Deny lab → GW01 mgmt |
  | 4 | Block | any | any | RFC1918 | – | yes | Deny lab → private nets |
  | 5 | Pass | any | LAB_SEG net | any | – | – | Internet egress |

  LAN (management) keeps its default allow + anti-lockout rules. No CLIENTS → SERVERS rule until DC01 exists.
- **Principle:** pf evaluates *quick* rules top-down and stops at the first match. GW01's own addresses are RFC1918,
  so the DNS / ping passes must sit above the RFC1918 block. `This Firewall` compiles to `(self)` = every GW01 address.
- **Verification (compiled ruleset, over SSH):**

  ```powershell
  ssh -t -i "$env:USERPROFILE\.ssh\sf-gw01" sfadmin@192.168.90.254 "sudo pfctl -sr | grep -E 'vmx1|vmx2|LAB_SEG'"
  ```

  **Verified output** (2026-12-06):

  ```text
  block drop in log on ! vmx2 inet from 192.168.80.0/24 to any
  block drop in log on ! vmx1 inet from 192.168.70.0/24 to any
  pass in quick on LAB_SEG inet proto tcp from (LAB_SEG:network) to (self) port = domain flags S/SA keep state label "20447f6d-…"
  pass in quick on LAB_SEG inet proto udp from (LAB_SEG:network) to (self) port = domain keep state label "20447f6d-…"
  pass in quick on LAB_SEG inet proto icmp from (LAB_SEG:network) to (self) keep state label "d0d0f7f1-…"
  block drop in log quick on LAB_SEG inet proto tcp from any to (self) port = ssh label "9ece93bf-…"
  block drop in log quick on LAB_SEG inet proto tcp from any to (self) port = http label "9ece93bf-…"
  block drop in log quick on LAB_SEG inet proto tcp from any to (self) port = https label "9ece93bf-…"
  block drop in log quick on LAB_SEG inet from any to <RFC1918> label "aeef31b7-…"
  pass in quick on LAB_SEG inet from (LAB_SEG:network) to any flags S/SA keep state label "c5744a78-…"
  ```

  The first two lines are OPNsense's automatic **anti-spoofing** rules: a packet claiming a SERVERS/CLIENTS source
  address that arrives on any other interface is dropped and logged. Full label UUIDs: ADR-0006.
- **Lessons:**
  - First draft put `53` and `GW_MGMT_PORTS` in the **source** port column — caught before Apply. Client source ports
    are random; service ports belong in the **destination** port.
  - Alias entries pasted with a leading space were rejected; paste clean values.
  - Saved rules are **not active until Apply**; `pfctl -sr` shows what is really loaded.
  - pf labels are rule UUIDs, not descriptions — grep by interface / group name, not by description text.
- **Rollback:** disable rules 3–5 (or all five) → Apply; the segments then fall back to OPNsense's default block.

## Step 13: Live traffic test (VERIFIED 2026-12-06, from SIEM01)

> Done from SIEM01 (192.168.70.10) at 15:57Z, all five rules behaved as written and the blocks appeared in Live View
> with their descriptions — see [SF-03 runbook](SF-03-siem01-splunk.md), step 8. Anti-spoofing test still PENDING (needs a CLIENTS VM).

When the first lab VM exists (e.g. on SERVERS, 192.168.70.10/24, gateway and DNS 192.168.70.254):

| Test | Expected |
|---|---|
| `nslookup example.com 192.168.70.254` | answer (rule 1) |
| `ping 192.168.70.254` | reply (rule 2) |
| TCP 443 / 22 to 192.168.70.254 | timeout; log entry for rule 3 |
| ping / TCP to 192.168.90.1, 192.168.80.x, 192.168.124.2, home LAN | timeout; log entry for rule 4 |
| HTTPS to an internet site | works (rule 5) |

Evidence: *Firewall → Log Files → Live View* filtered on the interface, plus the VM's command output.

---

## Next steps (PENDING)

1. ~~Live traffic test (Step 13)~~ — VERIFIED from SIEM01; anti-spoofing / egress-split test with a CLIENTS VM.
2. Restrict rule 5 (egress) to 80/443 (+ NTP if needed) once update sources are known (ADR-0006).
3. Regenerate web GUI certificate and SSH host key with a proper CN (`gw01.sf.home.arpa`); record new fingerprints.
4. Export `config.xml` backup (outside Git, or sanitized excerpt only — it contains password hashes).
5. Delete snapshot `GW01-26.7-fresh-install` once GW01 is stable (snapshots slow VM disks and grow).
6. `os-wazuh-agent` when SIEM01 exists.
7. ADR-0002 measurement: `vmware.log` Monitor Mode line for GW01.
