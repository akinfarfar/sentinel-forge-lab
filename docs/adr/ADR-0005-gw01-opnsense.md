# ADR-0005: Use OPNsense for the lab gateway GW01

- **Status:** Accepted
- **Date:** 2026-12-06
- **Deciders:** project owner

## Context

ADR-0004 makes GW01 the single choke point between the lab segments (VMnet2 servers, VMnet3 clients,
VMnet4 management) and the outside (WAN on VMnet8 NAT). GW01 must route, filter and log, and later feed the SIEM
(Wazuh) and be driven by automation (SOAR). The project rule is that every patch needs an approval, so the patch
process must be predictable. Candidates: OPNsense CE and pfSense CE (both FreeBSD based, both free for a lab).

## Alternatives considered

1. **pfSense CE** — mature, the largest body of community guides and videos; Wazuh agent only via manual or
   third-party packaging; CE releases are less frequent and less predictable; no first-class REST API in CE
   (community packages only).
2. **OPNsense CE** — official `os-wazuh-agent` plugin; fixed release cadence (two major releases a year plus frequent
   patch releases); built-in REST API covering most of the GUI; BSD-2-Clause license. Fewer third-party guides.
3. **Plain Linux router (nftables)** — maximum control and transparency; everything (GUI, DHCP, VPN, IDS, updates)
   assembled by hand; more effort before any lab VM has a network.

## Decision

GW01 runs **OPNsense CE** (installed 26.7, updated to 26.7.10p2 on 2026-12-06).

Implementation choices recorded with this decision:

| Choice | Value | Reason |
|---|---|---|
| RAM | **3072 MB** (plan was 2048 MB) | The installer requires ≥ 3000 MB for its live-copy ZFS install path |
| File system | **ZFS stripe** on one virtual disk | Boot environments give a rollback point for updates; redundancy is pointless on one virtual disk |
| ISO integrity | SHA256 matched **two independent sources** (mirror checksum file + release announcement) | Signature (`.sig`) verification **not done** — accepted for a lab; revisit before anything production-like |
| Addressing | GW01 is **.254** on every segment | The host already owns 192.168.90.1 on VMnet4; one rule (.254 = gateway) on all segments is easy to remember |
| Management interface | OPNsense **LAN** = VMnet4 (192.168.90.254/24) | The default anti-lockout rule lives on LAN, so management access survives rule mistakes |

## Why

The Wazuh plugin removes custom packaging work in the SIEM phase; the predictable release cadence fits the
patch-approval rule (patches can be planned and snapshotted); the REST API is the integration point for SOAR
playbooks (e.g. block an address from an alert). The license is permissive and simple.

## Consequences

- Many tutorials target pfSense: menu paths and option names differ, so guides must be translated, not copied.
- Frequent patch releases mean frequent approval requests; each one gets a VMware snapshot first.
- 3 GB RAM for the gateway reduces host RAM headroom (32 GB host) slightly.
- Updates replace base and kernel; the ZFS boot environment and the VMware snapshot are the two rollback paths.
- The self-signed web GUI certificate and the SSH host key were accepted on first use and verified out of band
  (VMware console); their CN is still the default `OPNsense.internal` — regeneration is PENDING.

## Evidence

VERIFIED 2026-12-06 — see [SF-02 GW01 runbook](../runbooks/SF-02-gw01-opnsense.md) and `evidence/SF-02/` items 8–21.

## Revisit trigger

- OPNsense drops or stops maintaining `os-wazuh-agent`, or the REST API cannot do what a SOAR playbook needs, or
- the release cadence becomes unpredictable or patches break the lab twice in a row, or
- the gateway moves to hardware (Pi / mini PC) where another product fits better.
