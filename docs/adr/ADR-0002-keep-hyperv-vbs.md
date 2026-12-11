# ADR-0002: Keep Hyper-V / VBS enabled alongside VMware

- **Status:** Accepted
- **Date:** 2026-12-04
- **Deciders:** project owner

## Context

Hyper-V is active on the host (`hypervisorlaunchtype Auto`), with VBS and HVCI (memory integrity) running
and VirtualMachinePlatform enabled. When Hyper-V is active, VMware Workstation cannot use VT-x directly and
instead runs on top of the Windows hypervisor (Host VBS / ULM mode), which can cost performance.
The owner uses WSL, which requires the Windows hypervisor.

## Alternatives considered

1. **Disable Hyper-V / VBS** (`bcdedit /set hypervisorlaunchtype off`) — VMware gets native VT-x and likely better
   performance; but WSL 2 stops working and the host loses VBS/HVCI protections.
2. **Keep Hyper-V / VBS** — WSL keeps working and host security features stay on; VMware may be slower.

## Decision

Keep Hyper-V, VBS and HVCI enabled. Measure VMware performance on the first VM before reconsidering.

## Why

WSL is needed, and the host security posture should not be weakened without measured evidence that
performance is actually a problem.

## Consequences

- VMware likely runs in Host VBS / ULM mode — to be confirmed.
- Nested virtualization inside VMware guests may be unavailable or limited.
- Hyper-V Default Switch and WSL networks remain and can change ranges after reboot; re-check before network changes.

## Evidence

- Host baseline 2026-12-04 (hypervisor, VBS, HVCI state).
- **Pending:** first VM's `vmware.log` monitor-mode line, boot time and CPU usage under load.

## Revisit trigger

- `vmware.log` shows ULM mode **and** measured VM performance (boot time, CPU, SIEM indexing) blocks the planned
  workload profiles, or
- WSL is no longer needed.
