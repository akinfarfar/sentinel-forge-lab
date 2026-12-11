# ADR-0004: Segment the VMware lab into host-only networks routed by GW01

- **Status:** Accepted
- **Date:** 2026-12-06
- **Deciders:** project owner

## Context

The lab needs separate networks for servers, clients and management so that traffic between them can be
filtered and logged, which is the raw material for the SIEM and detection work in later phases.
SF-00 verified that 192.168.70.0/24, 192.168.80.0/24 and 192.168.90.0/24 do not overlap any host network.
The original role mapping from the planning handoff could not be recalled, so this ADR fixes it.

Existing VMware networks stay as they are (earlier rule): VMnet1 host-only 192.168.23.0/24 and VMnet8 NAT 192.168.124.0/24.

## Alternatives considered

1. **One flat NAT network for all VMs** — simplest, VMs have internet at once; no segment boundary, nothing to route
   or log between roles, the host sits next to every VM.
2. **Separate host-only networks, each with a host adapter** — easy host access to every VM; the host becomes a
   second path between segments and between the home network and the lab, bypassing the gateway.
3. **Separate host-only networks, VMware DHCP off, host adapter only on management, all routing via GW01** — one
   choke point for inter-segment and outbound traffic; more setup, no VM internet until GW01 exists.

## Decision

Option 3.

| vmnet | Subnet | Role | Planned VMs | Type | Host adapter | VMware DHCP |
|---|---|---|---|---|---|---|
| VMnet2 | 192.168.70.0/24 | Servers | DC01, SIEM01 | host-only | off | off |
| VMnet3 | 192.168.80.0/24 | Clients | WS01, LNX01 | host-only | off | off |
| VMnet4 | 192.168.90.0/24 | Management | OPS01 | host-only | **on** (host 192.168.90.1, static) | off |
| VMnet8 | 192.168.124.0/24 | GW01 WAN (outbound via VMware NAT) | GW01 WAN side | NAT | unchanged | unchanged |

- All traffic between segments and all outbound traffic passes **GW01** (GW01 WAN on VMnet8), where it is filtered and logged for the SIEM.
- DHCP for clients is served later by GW01 or DC01, so leases are logged; servers use static addresses.
- The host reaches the lab only through VMnet4 (management) and, from there, via GW01.

## Why

A single, logged choke point is the point of the lab. Turning VMware DHCP off moves address assignment into
systems that produce logs. Keeping host adapters off the server and client segments stops the Windows host from
becoming an unmonitored route into or between segments and limits cross-contamination between home and lab.

## Consequences

- **No VM has internet access until GW01 is built**; until then, any test VM needs a manual IP.
- VMs on the **same** vmnet can reach each other directly (a virtual switch), whether or not a host adapter exists.
  VMs on **different** vmnets can reach each other only through GW01.
- The host cannot reach DC01, SIEM01, WS01 or LNX01 directly; management goes via VMnet4 → GW01.
- In the Virtual Network Editor, a host-only network without a host adapter is shown with type **Custom** — expected.
- GW01 needs four interfaces (VMnet8 WAN, VMnet2, VMnet3, VMnet4). Product choice is a separate decision (PENDING).

## Evidence

VERIFIED 2026-12-06 — see [SF-02 runbook](../runbooks/SF-02-vmware-lab-network.md), steps 4–5, and `evidence/SF-02/`.

## Revisit trigger

- A segment needs direct host access for a reason GW01 cannot serve, or
- a new role (e.g. DMZ / public service desk) needs its own segment, or
- the GW01 design changes (e.g. fewer interfaces, VLAN trunking).
