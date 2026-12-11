# ADR-0010: Firewall policy for the DMZ and ATTACK segments

- **Status:** Accepted
- **Date:** 2026-12-07 (NTP rules added 2026-12-08)
- **Deciders:** project owner
- **Extends:** [ADR-0006](ADR-0006-lab-segment-firewall-policy.md) (same pattern; ADR-0006 rules for SERVERS/CLIENTS unchanged)
- **Related:** [ADR-0009](ADR-0009-web-attack-defense-layer.md) (web attack-and-defense layer)

## Context

ADR-0009 adds two segments to GW01: `DMZ` (OPT3, VMnet5, 192.168.60.0/24, WEB01 = .10) runs deliberately
vulnerable web apps; `ATTACK` (OPT4, VMnet6, 192.168.50.0/24, KALI01 = .10) holds the attack VM. Both are
more dangerous than SERVERS/CLIENTS: a compromised app or an attack tool must not reach the rest of the lab,
the home LAN or the internet. Unlike the `LAB_SEG` group, the two segments need **different** rules
(only ATTACK may reach WEB01; only WEB01 may reach the SIEM).

## Alternatives considered

1. **Add DMZ and ATTACK to `LAB_SEG`** — one rule set; but `LAB_SEG` rule 5 gives internet egress, and the per-host
   exceptions would not fit a shared group.
2. **Per-interface rule sets, default no egress** — more lines, but each segment says exactly what it may do.

## Decision

Option 2. New aliases: `WEB01` = 192.168.60.10, `SIEM01` = 192.168.70.10, `WEB_PORTS` = 80, 443,
`SPLUNK_S2S` = 9997 (the OPNsense 26.7 rule editor would not accept a free-typed port, so a port alias is used).
Existing: `RFC1918`, `GW_MGMT_PORTS` (22, 80, 443).

**DMZ (OPT3)** — first match wins, all *quick*:

| # | Action | Proto | Source | Destination | Port | Log | Description / pf label |
|---|---|---|---|---|---|---|---|
| 1 | pass | TCP/UDP | DMZ net | This Firewall | 53 | – | DNS to GW01 (`1cc806f5…`) |
| 2 | pass | ICMP | DMZ net | This Firewall | – | – | Ping gateway (`2dd10f9c…`) |
| 3 | pass | UDP | DMZ net | This Firewall | 123 | – | NTP to GW01 (added 2026-12-08) |
| 4 | pass | TCP | WEB01 | SIEM01 | SPLUNK_S2S | yes | WEB01 → SIEM01 Splunk UF (`14074cdb…`) |
| 5 | block | TCP | any | This Firewall | GW_MGMT_PORTS | yes | Deny DMZ → GW01 mgmt (`b041f2f6…`) |
| 6 | block | any | any | RFC1918 | – | yes | Deny DMZ → private nets (`283bddc0…`) |
| 7 | pass | any | DMZ net | any | – | yes | TEMP DMZ egress — **disabled** by default |

**ATTACK (OPT4)**:

| # | Action | Proto | Source | Destination | Port | Log | Description / pf label |
|---|---|---|---|---|---|---|---|
| 1 | pass | TCP | ATTACK net | WEB01 | WEB_PORTS | yes | Kali → WEB01 web (`9282c0a6…`) |
| 2 | pass | ICMP | ATTACK net | WEB01 | – | yes | Ping WEB01 (`9da6b4f7…`) |
| 3 | pass | TCP/UDP | ATTACK net | This Firewall | 53 | – | DNS to GW01 (`d7e33bc4…`) |
| 4 | pass | ICMP | ATTACK net | This Firewall | – | – | Ping gateway (`0da6a3a1…`) |
| 5 | pass | UDP | ATTACK net | This Firewall | 123 | – | NTP to GW01 (added 2026-12-08) |
| 6 | block | TCP | any | This Firewall | GW_MGMT_PORTS | yes | Deny ATTACK → GW01 mgmt (`0c4c4e8c…`) |
| 7 | block | any | any | RFC1918 | – | yes | Deny ATTACK → private nets (`89e6e8e5…`) |
| 8 | pass | any | ATTACK net | any | – | yes | TEMP ATTACK egress — **disabled** by default |

- Pass rules to GW01 itself (DNS, ICMP, NTP) must sit **above** the RFC1918 block, because GW01's own addresses are
  RFC1918 (same lesson as ADR-0006; learned again with NTP, see Consequences).
- The ATTACK "allow" to WEB01 is logged on purpose: every attack connection leaves a firewall record next to the WAF record.
- WEB01 and KALI01 keep time from GW01 `ntpd` (`.60.254` / `.50.254`), with no public NTP fallback.
- No inbound rules from other segments to DMZ/ATTACK are needed: SERVERS/CLIENTS are blocked by ADR-0006 rule 4;
  the management LAN (host 192.168.90.1) keeps the default allow and reaches WEB01 for browsing and SSH
  (host route 192.168.60.0/24 via 192.168.90.254; **no** host route to ATTACK).

## Why

Default-deny egress turns the DMZ into a real containment zone: if an app is compromised it can talk only to GW01
DNS/NTP and (for WEB01's forwarder) one SIEM port. The ATTACK segment can reach exactly one target on two ports,
so an exercise cannot spill into the lab or the internet. Everything denied is logged for detection work (SF-NET-001).

## Consequences

- **Patching needs a window:** WEB01 / KALI01 updates (apt, container images) require enabling the TEMP rule,
  pressing **Apply**, updating, then disabling + Apply again. Unattended-upgrades on WEB01 cannot reach a mirror otherwise.
- The NTP rules were first added **below** the RFC1918 block and never matched (timesyncd packet count 0); the ATTACK
  NTP rule also had the wrong source (DMZ net). Both were fixed by moving the rules up and correcting the source.
- Enabling a rule has no effect until **Apply** — one test failed for that reason.
- pf labels are rule UUIDs; the map above is for SIEM rule-label lookups (prefixes only; full UUIDs in `pfctl -sr`).

## Evidence

Compiled rules VERIFIED 2026-12-07 via `pfctl -sr` (TEMP rules absent = disabled). Live tests VERIFIED from WEB01
(2026-12-08: SIEM01:9997 open, SIEM01:22 timeout, internet timeout after TEMP disabled) and from KALI01
(2026-12-08: WEB01 80/443 200; WEB01:22, SIEM01:9997, GW01:443, 1.1.1.1:443 timeout; Live View shows
"Deny ATTACK → private nets", "Deny ATTACK → GW01 mgmt", default deny for internet). NTP: WEB01 Stratum 2 via
`.60.254`; KALI01 synced via `.50.254`. Details: [SF-04 runbook](../runbooks/SF-04-web-dmz-lab.md) steps 5–7.

## Revisit trigger

- Phase B (public edge, WireGuard to GW01) needs new rules, or
- a lab app needs permanent egress, or
- a live test shows a rule not matching as written.
