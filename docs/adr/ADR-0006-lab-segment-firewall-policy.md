# ADR-0006: Firewall policy for the lab segments (SERVERS, CLIENTS)

- **Status:** Accepted
- **Date:** 2026-12-06
- **Deciders:** project owner

## Context

ADR-0004 routes all lab traffic through GW01; ADR-0005 makes GW01 an OPNsense firewall. With OPT1 (`SERVERS`,
192.168.70.0/24) and OPT2 (`CLIENTS`, 192.168.80.0/24) addressed, OPNsense blocks everything on them by default
(a new interface has no pass rules). The lab VMs need DNS and internet for updates, but must not reach the GW01
management plane, each other's segment without a reason, or any private network behind the VMware NAT —
which includes the **home LAN**. GW01's own addresses (.254 on each segment) are themselves RFC1918 addresses.

## Alternatives considered

1. **Allow any from the segments** (OPNsense LAN style) — nothing breaks; no segmentation, home LAN reachable from lab VMs.
2. **Per-interface rule sets** on SERVERS and CLIENTS — fine-grained; the same rules duplicated twice, easy to drift.
3. **One interface group `LAB_SEG` (SERVERS + CLIENTS) with a short ordered rule set** — one place to read and change;
   per-segment exceptions added later on the member interface.

## Decision

Option 3. Objects: interface group **`LAB_SEG`** = SERVERS + CLIENTS; alias **`RFC1918`** = 10.0.0.0/8, 172.16.0.0/12,
192.168.0.0/16; alias **`GW_MGMT_PORTS`** = 22, 80, 443.

Rules on `LAB_SEG`, first match wins (all *quick*):

| # | Action | Proto | Source | Destination | Port | Log | Description |
|---|---|---|---|---|---|---|---|
| 1 | pass | TCP/UDP | LAB_SEG net | This Firewall | 53 | – | DNS to GW01 |
| 2 | pass | ICMP | LAB_SEG net | This Firewall | – | – | Ping gateway (diag) |
| 3 | block | TCP | any | This Firewall | GW_MGMT_PORTS | **yes** | Deny lab → GW01 mgmt |
| 4 | block | any | any | RFC1918 | – | **yes** | Deny lab → private nets |
| 5 | pass | any | LAB_SEG net | any | – | – | Internet egress |

- Rules 1–2 come **before** rule 4 because GW01's own addresses are RFC1918; without them rule 4 would block DNS and ping to the gateway.
- Rule 4 blocks SERVERS ↔ CLIENTS, the management segment, the VMware NAT network and the home LAN in one line.
- LAN (management, VMnet4) keeps the OPNsense default allow + anti-lockout.
- **No CLIENTS → SERVERS rule yet.** When DC01 exists, add narrow AD rules (DNS, Kerberos, LDAP, SMB, RPC…) above rule 4.

## Why

One readable rule set that matches the lab's purpose: lab VMs get name resolution and updates; everything that
could pivot (gateway management, other segments, home network) is blocked **and logged**, so later detection work
has denied-traffic events to analyse.

## Consequences

- Rule 5 still allows any port to the internet. PLANNED: restrict to 80/443 (+ NTP if needed) once update sources are known.
- Blocks are logged; log volume must be watched once VMs run.
- Exceptions must be placed above rule 4 or they never match.
- pf labels in `pfctl -sr` are rule UUIDs, not descriptions; the UUID → description map below is used for SIEM mapping.

| Rule | pf label (UUID) |
|---|---|
| 1 DNS to GW01 | `20447f6d-09d3-497b-809e-6a92006773ef` |
| 2 Ping gateway | `d0d0f7f1-7388-4216-8109-2f22586118fc` |
| 3 Deny lab → GW01 mgmt | `9ece93bf-9b21-41cd-a1dd-a9447cfd163d` |
| 4 Deny lab → private nets | `aeef31b7-110c-4124-914e-5c7068e1a9b4` |
| 5 Internet egress | `c5744a78-3ee7-4339-a876-724618b50bce` |

## Evidence

Compiled rules VERIFIED 2026-12-06 via `pfctl -sr` — [SF-02 GW01 runbook](../runbooks/SF-02-gw01-opnsense.md), step 12.
Live traffic test: **VERIFIED** 2026-12-06 15:57Z from SIEM01 (rules 1–5), blocks visible in Live View 16:01Z —
[SF-03 runbook](../runbooks/SF-03-siem01-splunk.md), step 8. Anti-spoofing test: PENDING (needs a CLIENTS VM).

Update 2026-12-06: rule 5 (any port) lets lab VMs reach external resolvers directly (53/853), bypassing GW01 DNS — see
[ADR-0008](ADR-0008-gw01-dns-over-tls.md). Rule 5 uses `(LAB_SEG:network)` = both subnets, so a CLIENTS VM spoofing a SERVERS
source could still pass to the internet (anti-spoof rules are not `quick`) — to test; candidate fix: split rule 5 per interface.

Update 2026-12-07: two further segments (DMZ, ATTACK) use their own per-interface rule sets with no internet egress —
see [ADR-0010](ADR-0010-dmz-attack-firewall-policy.md). The `LAB_SEG` rules above are unchanged.

## Revisit trigger

- DC01 is built (AD rules CLIENTS → SERVERS), or
- the SIEM shows lab VMs needing egress other than web, or
- a live test shows a rule not matching as written.
