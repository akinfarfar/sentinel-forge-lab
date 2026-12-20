# SF-03 Runbook: WS01 (Windows 11 client → Splunk UF, Sysmon)

_Steps 1–12 performed and **VERIFIED 2026-12-15 (UTC)**, step 13 **2026-12-16 (UTC)**._
Decision: [ADR-0016](../adr/ADR-0016-windows-endpoint-telemetry.md). Transport pattern: [ADR-0011](../adr/ADR-0011-authenticated-log-transport.md).
Live config copies: [infrastructure/ws01/](../../infrastructure/ws01/README.md). Evidence: [evidence/SF-03/WS01.md](../../evidence/SF-03/WS01.md).

Each step: **goal → principle → command → expected → verification → rollback** (+ problems met / lessons).

## Result at a glance

| Item | State |
|---|---|
| ISO: Windows 11 Enterprise Evaluation 26300.9457 (26H2), Authenticode of the boot and setup binaries valid | VERIFIED (no vendor hash published) |
| WS01 VM: 2 vCPU, 4096 MB, UEFI + Secure Boot, vTPM (partial encryption), e1000e on VMnet3, **SATA** disk on the HDD | VERIFIED |
| Windows: `WS01`, 192.168.80.10/24 via .80.254 (DNS .80.254), local user `sfadmin`, VMware Tools, tz UTC, w32time | VERIFIED |
| GW01 LAB_SEG rule WS01 → SIEM01 TCP 9997 (log), above the RFC1918 block; SIEM01 ufw 9997 from .80.10 | VERIFIED |
| Splunk UF 10.6.2.5 (SHA512 + Authenticode), service account `NT SERVICE\SplunkForwarder` | VERIFIED |
| Client cert `ws01-uf` from the **offline** lab CA, mTLS to SIEM01, `useACK`; SIEM01 CN list + index `wineventlog` | VERIFIED |
| Security / System / Application / PowerShell → `wineventlog`; 4688 with command line; 4104 | VERIFIED |
| In-box Sysmon + SwiftOnSecurity config → EID 1/3/8/11/22 in Splunk with hashes and parent image | VERIFIED |
| UF management port 8089 off; reboot keeps time, services and connection; snapshot `WS01-base-install` (powered off) | VERIFIED |
| Follow-up: w32time poll interval 900 s (clock was 8.4 s behind after a cold boot); noise triage EID 8 / 4688; UF reconnect pattern | VERIFIED 2026-12-16 |

## Conventions

- Every block says where it runs: **host PowerShell**, **WS01** (admin PowerShell), **SIEM01**, **GW01** (web GUI).
- WS01 guard: `if ($env:COMPUTERNAME -eq 'WS01') { … } else { "YANLIS MAKINE: $env:COMPUTERNAME" }`.
  SIEM01 guard: `if [ "$(hostname)" = siem01 ]; then … else echo "YANLIS MAKINE: $(hostname)"; fi`.
- Until VMware Tools is installed, do **not** paste into the console (keyboard-layout mangling); type short commands.
- In Windows PowerShell 5, download with `curl.exe`, not `Invoke-WebRequest` (progress bar makes it very slow).
- `` `r`n `` is expanded only inside **double** quotes in PowerShell. A single-quoted replacement writes the
  backticks literally (happened once in step 12, caught by reading the file back).

## Step 1: ISO and VM

- **ISO:** `26300.9457.260913-1737.26h2_ge_release_svc_refresh_CLIENTENTERPRISEEVAL_OEMRET_x64FRE_en-us.iso` on the
  HDD. Microsoft publishes no hash for the evaluation ISO, so: SHA256 recorded (`BC3F2408…199C10E38`), and
  `Get-AuthenticodeSignature` on the mounted ISO: `setup.exe` (CN=Microsoft Corporation), `sources\setup.exe`,
  `setuphost.exe`, `efi\boot\bootx64.efi` (CN=Microsoft Windows) all `Valid`; `install.wim` index = Windows 11
  Enterprise Evaluation 10.0.26300.
- **VM:** `<LAB_HDD>\SentinelForge\VMs\WS01`, guest `windows11-64`, 2 vCPU, 4096 MB, UEFI + Secure Boot, vTPM. VMware
  requires partial encryption for a vTPM; the encryption password lives only in the password manager and the
  `encryption.*` lines of the `.vmx` are never copied anywhere.
- **Network:** the wizard left the adapter on NAT → changed to custom **VMnet3** before first boot (e1000e).
- **Rollback:** delete the VM folder (nothing else references it).

## Step 2: Install — root cause of the failed installs

Symptoms, in order: first boot offered "upgrade from media"; after install the NVMe boot entry did nothing; a clean
reinstall failed the same way; turning Secure Boot off did **not** help (hypothesis disproven); WinPE showed the
partitions but no Windows and an empty ESP; `setupact.log` ended before *Apply WIM*; the classic setup reset the VM
at ~25 %.

**Root cause (from `vmware.log`):** NVMe WRITE commands took **7.5–10.8 s** while other VMs on the same 5400 rpm HDD
were busy; the guest timed out, reset the controller (`CC.EN`) and then requested a hard reset of the VM.

**Fix:** a new **SATA** virtual disk (an encrypted VM refuses to attach the old unencrypted disk) and the other HDD VMs
(WAZUH01, WEB01) powered off during the install. Install then completed in one pass. Secure Boot re-enabled.

**Lesson:** on a slow shared disk, the virtual NVMe controller's timeout behaviour turns latency into a guest reset;
read `vmware.log` before blaming firmware or media.

## Step 3: Windows baseline

- Hostname `WS01`, Ethernet0 static 192.168.80.10/24, gateway + DNS 192.168.80.254, local user `sfadmin`.
- VMware Tools installed (Running / Automatic) — needed for clipboard paste.
- Verified: `Confirm-SecureBootUEFI` True, `Get-Tpm` present/ready True.
- Egress test (ADR-0006): `1.1.1.1:443` True; `192.168.80.254:443` False (mgmt block); `192.168.70.10:9997` False
  **before** step 4 (RFC1918 block) — the expected starting point.

## Step 4: GW01 rule and SIEM01 host firewall (approved 2026-12-15 13:12 UTC)

- **Principle:** OPNsense evaluates **interface group** rules before interface rules, so the exception must sit in
  the `LAB_SEG` group **above** "Deny lab → private nets", not on the CLIENTS interface.
- **GW01:** alias `WS01` = 192.168.80.10; LAB_SEG rule *pass, log, TCP, WS01 → SIEM01 port 9997*,
  description "WS01 → SIEM01 Splunk UF". `pfctl -sr`: the pass line (label `e419d68a…`) is directly above the RFC1918
  block (label `aeef31b7…`).
- **SIEM01:** `sudo ufw allow from 192.168.80.10 to any port 9997 proto tcp comment 'WS01 UF'` (rule 6).
- **Verification:** `Test-NetConnection 192.168.70.10 -Port 9997` from WS01 → True.
- **Rollback:** disable the GW01 rule + Apply; `sudo ufw delete <n>` on SIEM01.

## Step 5: Universal Forwarder install

- Package `splunkforwarder-10.6.2.5-b07ce3b48d58-windows-x64.msi` (downloaded on WS01 with `curl.exe`):
  SHA512 equals the vendor `.sha512`; Authenticode `Valid`, CN=Splunk LLC.
- Install (WS01):
  ```powershell
  msiexec /i C:\sf-pkg\splunkforwarder-10.6.2.5-b07ce3b48d58-windows-x64.msi AGREETOLICENSE=Yes SPLUNKUSERNAME=admin GENRANDOMPASSWORD=1 LAUNCHSPLUNK=0 SERVICESTARTTYPE=auto /quiet /L*v C:\sf-pkg\uf-install.log
  ```
  Exit code 0; service `SplunkForwarder` runs as the virtual account `NT SERVICE\SplunkForwarder` (not SYSTEM).
  `GENRANDOMPASSWORD=1` means the local admin password is never typed or shown; the management port is disabled
  later anyway (step 12).
- **Rollback:** `msiexec /x` with the same MSI.

## Step 6: Client certificate from the offline CA

- **WS01:** key + CSR with the UF's bundled OpenSSL (3.5.9): RSA 3072, CN `ws01-uf`, in
  `…\etc\auth\sf\` (inheritance removed; SYSTEM / Administrators full, `NT SERVICE\SplunkForwarder` read).
- **SIEM01:** CSR verified (`openssl req -verify`), lab CA key restored from the BitLocker USB into a 700 directory,
  signed with `client.ext` (CA:FALSE, digitalSignature, EKU clientAuth), CA key shredded (`CA-KEY-TEMIZ`).
  Result: serial `3AB7232DB9BE999417FCC5F1CE8C826E35B628FA`, issuer `SF Lab Root CA`, valid to 2028-12-14,
  public key hash `8b790b7e1f04b6a0` = WS01 key. New `.srl` hash `30228edea652e0f2` copied back to the USB.
- **WS01:** `ws01-uf.pem` = certificate + key (Splunk's `clientCert` format), CA as `sf-lab-ca.pem`.

## Step 7: SIEM01 receiver

- `sf_receiver/local/inputs.conf` `[SSL]`: `sslCommonNameToCheck = web01-uf, wazuh01-uf, ws01-uf`
  (backup `~/sf_receiver-inputs.conf.bak2`). Note: on SIEM01 the TLS settings live in the **`[SSL]`** stanza, so
  `btool inputs list SSL`, not `splunktcp-ssl:9997`.
- `sf_indexes/local/indexes.conf`: new `[wineventlog]` (90 days, 5 GB) (backup `~/sf_indexes.conf.bak2`).
- Splunk restarted; WEB01 and WAZUH01 forwarders reconnected on their own.

## Step 8: UF configuration and first connection

- App `sf_ws01_uf` with `outputs.conf` / `server.conf` (see infrastructure copy). Start → `splunkd.log`:
  `Connected to idx=192.168.70.10:9997 using ACK`; SIEM01 sees the client certificate SHA256 `33:1D:DC:7D…EE:08:1E`.
- `index=_internal host=WS01` → 874 events from 7 sources.

## Step 9: Clock incident (data quality, kept)

- **Symptom:** WS01 events in Splunk dated ~11 h in the future.
- **Cause:** the VM booted with a Pacific time zone while the VMware RTC carries the **host's local time**; Windows
  read the RTC as local Pacific time and its UTC clock ended up hours ahead.
- **Fix:** `Set-TimeZone -Id UTC`, w32time peer `time.windows.com,0x9`, resync.
- **Decision:** keep the 3,719 future-dated events (Application 289, PowerShell Operational 384, Security 2,252,
  System 772, Windows PowerShell 22), document them, no delete. Window: 2026-12-15 ~12:00–16:55 UTC.
- **Detection idea:** `_indextime - _time` per host (see [detection/](../../detection/README.md), candidates).

## Step 10: Event logs, audit policy, script block logging

- `inputs.conf` channels (classic format, `start_from = oldest`) → index `wineventlog`.
- `Restart-Service` failed while the service was `StartPending`; use `splunk.exe restart` instead.
- Audit policy by subcategory with `auditpol` (previous state saved to CSV), `SCENoApplyLegacyAuditPolicy = 1`,
  command line in 4688, script block logging, Security log 256 MB. Full list:
  [infrastructure/ws01/README.md](../../infrastructure/ws01/README.md).
- **Verification:** 4624 / 4672 / 5379 arriving; 4688 with `Process_Command_Line` (`whoami.exe /groups`);
  4104 with the test marker `SF-TEST-4104`.
- 4688 noise from `splunkd` helper processes noted; no filter yet (any filter must be narrow).

## Step 11: Sysmon (in-box)

- `Enable-WindowsOptionalFeature -Online -FeatureName Sysmon` (no restart needed), config SwiftOnSecurity
  `sysmonconfig-export.xml` (SHA256 `055febc6…bc87162`, checked independently), `sysmon -accepteula -i`;
  driver `SysmonDrv` and service `Sysmon` Running / Automatic; schema 4.91.
- UF stanza `WinEventLog://Microsoft-Windows-Sysmon/Operational`.
- **Problem:** `splunkd.log` `errorCode=5` (ACCESS_DENIED) on the Sysmon channel. The channel's ACL
  (`wevtutil gl … channelAccess`) allows only SYSTEM, Administrators, Backup/Server Operators and *Event Log Readers*.
  **Fix:** `Add-LocalGroupMember -Group 'Event Log Readers' -Member 'NT SERVICE\SplunkForwarder'` + UF restart.
- **Verification (15 min):** EID 1 = 365, 11 = 43, 8 = 40, 3 = 6, 22 = 5, 16 = 1, 4 = 1; `whoami` EID 1 with
  `CommandLine`, `Hashes` (MD5/SHA256/IMPHASH), `User`. `ParentImage` was `-` for a shell opened **before** Sysmon
  was installed and `powershell.exe` for a new shell.

## Step 12: Hardening, reboot, snapshot

- `server.conf` `[httpServer] disableDefaultPort = true` → nothing listens on 8089 (CLI commands that need the
  management port stop working; `btool` still works). `[tcpout] sslVerifyServerCert = true` silences the start-up
  warning. Verified with `btool outputs list tcpout --debug` and an ESTABLISHED 9997 connection.
- **Reboot:** time zone stays UTC, services Running, 9997 ESTABLISHED. `w32tm` showed `Local CMOS Clock` right after
  boot (first sync not yet due); `w32tm /resync /force` → source `time.windows.com`. A 40–60 s difference seen
  between WS01 and the host was the **host** clock being unsynchronised (fixed by the owner).
- Lag after reboot: `_indextime - _time` min −0.9 s, max 202 s, avg 26 s over 3,840 events = backlog drained after the
  restart, not clock skew.
- GW01 Live View: pass entries labelled "WS01 → SIEM01 Splunk UF"; a new connection every 30 s (source port +1),
  the same pattern appears for WEB01 (2026-12-15 11:21–11:25 UTC), so it is forwarder behaviour, not a WS01 issue
  (consistent with the `autoLBFrequency` default of 30 s).
- Snapshot `WS01-base-install` taken **powered off**.

## Step 13: Follow-up (2026-12-16)

- **Config drift:** live `inputs.conf` = Git copy, line by line.
- **Old disk:** the WS01 folder holds only `WS01.vmdk` (base of snapshot `WS01-base-install`) and
  `WS01-000001.vmdk` (active delta, referenced by `sata0:0.fileName`). The unencrypted NVMe disk from step 2 no longer
  exists; nothing to delete.
- **Clock after a cold boot:** `w32tm /query /status` showed `Local CMOS Clock`, `Last Successful Sync: unspecified`;
  `w32tm /stripchart` **+8.43 s** (local clock behind) — matches `min(_indextime - _time)` = 7.6 s in Splunk.
  `SpecialPollInterval` was **16384 s**; the `0x1` flag in `time.windows.com,0x9` makes w32time use it, so a sync
  missed at boot is retried only hours later (most likely cause; the failed boot-time attempt itself was not captured).
  Fix (WS01):
  ```powershell
  Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\TimeProviders\NtpClient' -Name SpecialPollInterval -Value 900
  Restart-Service w32time; w32tm /resync /force
  ```
  Result: synced 11:17:23, offset +0.58 s; next sync **without manual action** 11:33:44 (one interval later),
  offset +0.31 s and converging (w32time slews). **Cold-boot test** (power off → on): boot 11:54:31 UTC, first sync
  12:12:30 without manual action, offset +0.75 s. There is still no sync **at** boot, so events from the first
  ~15–20 minutes after a cold boot carry the RTC error (a few seconds, since the host clock is synchronised).
  Rollback: value 16384 + restart.
- **Sysmon EID 8:** 178 of 181 events in 24 h from one SYSTEM process with `StartFunction = CtrlRoutine` (console
  control handler threads created in console processes at stop/shutdown — splunkd helpers, svchost). The source shows
  as `<unknown process>` because Sysmon cannot open it (protected process; csrss.exe is the expected source — not
  proven by PID, PIDs change per boot). Decision: **no ingestion filter** (~180 / day); detections on EID 8 exclude
  `StartFunction = CtrlRoutine`.
- **4688 noise:** ~half of 1,831 events / 24 h are Splunk processes (`splunkd`, `btool`, `splunk-*.exe`,
  `openssl`, `cmd`). `splunk-regmon.exe` starts come in **bursts of 40 in the hours with forwarder restarts**
  (2026-12-15 17:00 and the 2026-12-16 boot), none in between → restart-driven, not a loop. Decision: no filter;
  detections exclude `Creator_Process_Name` under the UF `bin` folder only where needed.
- **UF reconnect every 30 s:** seen for WEB01 too (step 12) → forwarder behaviour.
- **Edge agent after a lab restart:** GW01 blocked `10.200.0.2 → WAZUH01:1514` as *state violation* for ~30 s
  (old TCP session without pf state), then the agent opened a new connection (pass). Expected after GW01/WAZUH01
  restarts.

## Lessons

1. Slow shared disk + virtual NVMe = guest controller reset → hard reset. Check `vmware.log` latency first.
2. An encrypted VM (vTPM) refuses unencrypted existing disks; create new disks from inside the VM settings.
3. The VMware RTC is host-local time; set the guest time zone before the first boot of the data path, and alert on
   `_indextime - _time`.
4. Group rules before interface rules in OPNsense: put lab exceptions in `LAB_SEG`, above the RFC1918 block.
5. Splunk virtual service accounts cannot read every event channel; check `channelAccess` and use *Event Log Readers*
   instead of running the UF as SYSTEM.
6. A hypothesis that a test disproves stays in the runbook (Secure Boot, w32time service start type): it saves the
   next person the same detour.
7. Compare clocks against one external reference (`w32tm /stripchart /computer:time.windows.com`), not against each
   other.
8. Windows outside a domain with an `0x1` peer uses `SpecialPollInterval`; check it before trusting w32time after a
   cold boot.
