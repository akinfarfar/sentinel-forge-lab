# SF-02 Runbook: VMware lab networks (VMnet1/8 repair, VMnet2/3/4)

_All steps below were performed and **VERIFIED on 2026-12-06 (UTC)** unless marked otherwise._
Host: Windows 11 Pro, VMware Workstation Pro 26.x. Commands run in an elevated PowerShell unless noted.
Design decision: [ADR-0004](../adr/ADR-0004-lab-network-segmentation.md).

## Result at a glance

| vmnet | Type (Editor) | Subnet | Host adapter IP | VMware DHCP | State |
|---|---|---|---|---|---|
| VMnet1 | Host-only | 192.168.23.0/24 | 192.168.23.1 (PrefixOrigin Dhcp) | on | VERIFIED (repaired) |
| VMnet8 | NAT (gw 192.168.124.2) | 192.168.124.0/24 | 192.168.124.1 (PrefixOrigin Dhcp) | on (.128–.254) | VERIFIED (repaired) |
| VMnet2 | Custom (host-only, no adapter) | 192.168.70.0/24 | — | off | VERIFIED (new) |
| VMnet3 | Custom (host-only, no adapter) | 192.168.80.0/24 | — | off | VERIFIED (new) |
| VMnet4 | Host-only | 192.168.90.0/24 | 192.168.90.1 (PrefixOrigin Manual) | off | VERIFIED (new) |

---

## Step 1: Read the existing VMware network configuration (read-only)

- **Goal:** know what VMware believes is configured before changing anything.
- **Principle:** VMware Workstation 26.x is a 64-bit application, so its settings live under
  `HKLM:\SOFTWARE\VMware, Inc.\VMnetLib\VMnetConfig` — **not** under `WOW6432Node`. Older guides point to
  `WOW6432Node` (the 32-bit registry view used by 32-bit programs via *registry redirection*); looking there finds nothing.
- **Commands:**

  ```powershell
  Get-ChildItem "HKLM:\SOFTWARE\VMware, Inc.\VMnetLib\VMnetConfig" |
    ForEach-Object { [pscustomobject]@{ Net = $_.PSChildName; Subnet = (Get-ItemProperty $_.PSPath).IPSubnetAddress } }
  Get-Content "C:\ProgramData\VMware\vmnetdhcp.conf"
  Get-Service VMnetDHCP, "VMware NAT Service"
  ```

- **Found:** vmnet1 `IPSubnetAddress` 192.168.23.0, vmnet8 192.168.124.0; `vmnetdhcp.conf` matches
  (NAT gateway 192.168.124.2, range .128–.254); VMnetDHCP and VMware NAT Service **Running**.
- **Rollback:** not needed (read-only).

## Step 2: Problem — host adapters with APIPA only

- **Symptom:** the host adapters *VMware Network Adapter VMnet1* and *VMnet8* had only a `169.254.x.x` address
  (PrefixOrigin `WellKnown`), DHCP disabled on the adapter, and no static address.
- **Check:**

  ```powershell
  Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias "VMware Network Adapter VMnet*" |
    Format-Table InterfaceAlias, IPAddress, PrefixLength, PrefixOrigin
  ```

- **Why it matters:** with APIPA the host cannot talk to VMs on VMnet1 / VMnet8 by their subnet; NAT and DHCP
  for VMs still work, so the fault is easy to miss.

## Step 3: Failed attempt — re-Apply without a change

- **Tried:** Virtual Network Editor → *Change Settings* → select VMnet1/VMnet8 → *Apply* with no change.
- **Result:** nothing was rewritten; adapters stayed on APIPA.
- **Lesson:** the Editor only acts on a real difference. To force it to rebuild an adapter, the setting has to change.

## Step 4: Fix — recreate the host adapters

- **Goal:** VMnet1 host = 192.168.23.1/24, VMnet8 host = 192.168.124.1/24, subnets unchanged.
- **Procedure (per network, VMnet1 then VMnet8):** Editor → *Change Settings* → uncheck
  **Connect a host virtual adapter to this network** → *Apply* (adapter removed; VMnet1 now shows type *Custom*,
  Host Connection "-") → re-check it → *Apply*.
- **Verification:** the Step 2 command shows

  ```text
  VMware Network Adapter VMnet1  192.168.23.1   24  Dhcp
  VMware Network Adapter VMnet8  192.168.124.1  24  Dhcp
  ```

  Both adapters `Up`.
- **How it works in this version:** when VMware DHCP is **on** for a vmnet, the host's `.1` address is handed out by
  the VMnetDHCP service (PrefixOrigin `Dhcp`), not set statically. If VMnetDHCP is stopped, the host adapter falls back
  to APIPA. The old adapters had DHCP disabled and no static IP, so they could only ever get APIPA — the **likely root cause**.
- **Rollback:** repeat the uncheck → Apply (removes the adapter); the subnet definitions are not touched.

## Step 5: Create VMnet2, VMnet3, VMnet4

- **Goal:** the three lab segments from ADR-0004.
- **Procedure:** Editor → *Change Settings* → *Add Network* → choose vmnet number → *Host-only*, then:

  | vmnet | Subnet IP / mask | Connect host adapter | Use local DHCP |
  |---|---|---|---|
  | VMnet2 | 192.168.70.0 / 255.255.255.0 | unchecked | unchecked |
  | VMnet3 | 192.168.80.0 / 255.255.255.0 | unchecked | unchecked |
  | VMnet4 | 192.168.90.0 / 255.255.255.0 | **checked** | unchecked |

  → *Apply*.
- **Verification:** Editor screenshot shows VMnet2 and VMnet3 as type *Custom* (host-only without a host adapter,
  DHCP off) and VMnet4 as *Host-only*; PowerShell shows

  ```text
  VMware Network Adapter VMnet4  192.168.90.1  24  Manual
  ```

  With VMware DHCP off, the host address is static (`Manual`). VMnet1 and VMnet8 unchanged.
- **Rollback:** Editor → select the vmnet → *Remove Network* → *Apply*.

## Step 6: Reboot persistence check (PENDING)

- **Goal:** prove the repair and the new networks survive a reboot (the original fault may have appeared after one).
- **After a normal restart, run:** Step 1 service check + Step 2 address check.
- **Expected:** VMnet1 192.168.23.1, VMnet8 192.168.124.1 (`Dhcp`), VMnet4 192.168.90.1 (`Manual`); no `169.254.x`.
  No adapter for VMnet2 / VMnet3 (by design).
- **If APIPA returns:** check `Get-Service VMnetDHCP` first.

## Connectivity model (for later tests)

- VMs on the **same** vmnet reach each other directly, with or without a host adapter.
- VMs on **different** vmnets reach each other only through GW01 (not built yet).
- The host reaches VMnet4 only; DC01 / SIEM01 / WS01 / LNX01 are not reachable from the host by design.

## Rollback of the whole phase

Remove VMnet4, VMnet3, VMnet2 (Step 5 rollback). VMnet1/VMnet8 stay as repaired; reverting them to APIPA has no value.
