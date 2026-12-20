# ADR-0016: Windows endpoint telemetry from WS01 (UF, in-box Sysmon, classic event format)

- **Status:** Accepted
- **Date:** 2026-12-15
- **Deciders:** project owner
- **Related:** [ADR-0007](ADR-0007-splunk-centric-siem.md) (Windows via Splunk UF), [ADR-0011](ADR-0011-authenticated-log-transport.md)
  (mTLS pattern), [ADR-0006](ADR-0006-lab-segment-firewall-policy.md) (LAB_SEG policy), [ADR-0001](ADR-0001-vm-disk-placement.md)
  (disk placement); runbook [SF-03 WS01](../runbooks/SF-03-ws01-windows-uf.md); files in
  [infrastructure/ws01/](../../infrastructure/ws01/README.md).

## Context

The lab had no Windows telemetry. Most SOC detection work (process creation, PowerShell, logons) is Windows-centric,
and ADR-0007 already chose the Splunk Universal Forwarder for Windows. DC01 does not exist yet; a domain is a larger
step than one endpoint. Constraints measured on 2026-12-15:

- The host system drive had **15.9 GiB free** (below the 40 GiB floor in ADR-0001) because of non-lab data.
- The lab HDD (5400 rpm) is shared by several running VMs.
- The owner cannot sign in to splunk.com, so Splunkbase apps (including the Splunk Add-on for Microsoft Windows and
  the Sysmon add-on) cannot be downloaded.
- Windows 11 26H2 ships Sysmon as an optional feature.

## Alternatives considered

1. **DC01 first, then a domain-joined client** — realistic AD data; but two VMs, more RAM and disk at once.
2. **One standalone client WS01 on CLIENTS now, DC01 later** — smaller step; local accounts only.
3. **Wazuh agent on Windows instead of UF** — reuses WAZUH01; but alerts only, no raw event search in Splunk.
4. **Sysinternals Sysmon vs. in-box Sysmon** — the standalone build is the long-standing reference; the in-box
   build is updated with Windows and needs no third-party download.
5. **XML (`renderXml = true`) vs. classic format** — XML is what the Splunk add-ons expect; classic is readable and
   field-extracted by Splunk's default key=value extraction without any add-on.

## Decision

1. Build **WS01** (Windows 11 Enterprise Evaluation, 2 vCPU, 4 GB, vTPM + Secure Boot, partial VM encryption) on
   CLIENTS 192.168.80.10, disk on the lab HDD (ADR-0001), **SATA** virtual disk.
2. **Splunk UF 10.6.2.5** → SIEM01:9997 with the ADR-0011 pattern: key generated on WS01, CSR signed with the
   **offline** lab CA, client CN `ws01-uf`, server CN `siem01` verified, `useACK`. UF management port 8089 off.
3. New index **`wineventlog`** (90 days, 5 GB cap). Channels: Security, System, Application, PowerShell
   Operational, Windows PowerShell, Sysmon Operational. **Classic format**, no Splunkbase add-on.
4. **In-box Sysmon** with the SwiftOnSecurity configuration (hash recorded). The forwarder's virtual account is
   added to *Event Log Readers* so it can read the Sysmon channel.
5. Audit policy by subcategory (process creation with command line, logon, account and group management, policy
   change) and PowerShell script block logging (4104).
6. Network: one narrow LAB_SEG rule WS01 → SIEM01 TCP 9997 above the RFC1918 block, plus a ufw rule on SIEM01.

## Why

- One endpoint gives the full Windows data path (OS audit → UF → mTLS → index → search) now, without waiting for AD.
- Reusing the mTLS pattern and the offline CA keeps one way of onboarding every log source.
- Classic format works today without Splunkbase; switching to XML is a single setting once the add-on is available.
- In-box Sysmon removes an external download and is serviced with Windows Update.

## Consequences

- **No add-on CIM mapping:** field names are the raw Windows names (`Process_Command_Line`, `New_Process_Name`, …).
  Detections written now must be adjusted (or aliased) if the add-on and XML are adopted later.
- Local accounts only until DC01: no Kerberos, no domain logon events.
- **Data quality incident (kept, not deleted):** WS01 ran with a Pacific time zone over a host-local RTC for its first
  hours; 3,719 events from 2026-12-15 ~12:00–16:55 UTC are stamped **about +11 h in the future**. Searches over that
  window must use `_indextime`. Fixed with time zone UTC + w32time; persistence proven after a reboot.
- The host system drive is below the ADR-0001 floor; the owner **accepted the risk** on 2026-12-15 until space is
  needed (reclaim candidates: SIEM01 `.vmem` files, 2 × 8 GiB). WS01 itself is on the HDD.
- WS01 snapshots must be taken **powered off** (encrypted VM with vTPM).
- 4688 shows many `splunkd` helper processes; any filter must be narrow (exact parent + image), never a blanket drop.
- Sysmon EID 8 (CreateRemoteThread) shows ~180 events/day with `SourceImage = <unknown process>`; inspected
  2026-12-16: almost all are `CtrlRoutine` threads from a SYSTEM process → kept, excluded in detections, not at ingestion.
- Standalone Windows needs `SpecialPollInterval = 900` for w32time (default 16384 s left WS01 8.4 s behind after a
  cold boot) — addendum 2026-12-16.

## Evidence

[evidence/SF-03/WS01.md](../../evidence/SF-03/WS01.md) items X01–X24.

## Revisit trigger

- Splunkbase access works → evaluate the Windows and Sysmon add-ons with `renderXml = true`.
- DC01 is built → domain-join WS01, add DC channels, re-check audit policy via GPO instead of `auditpol`.
- Windows in-box Sysmon schema or behaviour diverges from the SwiftOnSecurity config (config errors in EID 255/16).
- Host system drive below 10 GiB free.
