# ADR-0009: Web attack-and-defense layer (internal DMZ first, public decoy edge second)

- **Status:** Accepted (2026-12-07) — Phase A implemented and VERIFIED 2026-12-08; Phase B not started (needs separate approval)
- **Date:** 2026-12-07
- **Deciders:** project owner
- **Related:** ADR-0004 (lab segmentation), ADR-0006 (LAB_SEG firewall policy), ADR-0007 (Splunk-centric SIEM),
  ADR-0008 (GW01 DoT), [ADR-0010](ADR-0010-dmz-attack-firewall-policy.md) (DMZ / ATTACK firewall policy)

## Context

The lab has a hardened OCI edge (`sf-edge01`, A1 1 OCPU / 4 GB, Ubuntu 24.04, NSG: SSH from the home /32 only),
a segmented VMware lab behind GW01 (OPNsense) and SIEM01 (Splunk 10.6.2.5, Developer License 10 GB/day).
The owner holds a domain and wants a web layer to (a) practise attacks against deliberately vulnerable apps and
then build WAF rules and Splunk detections, and (b) later study real internet scanner traffic.

These two goals have very different risk profiles:

| Goal | Needs internet exposure? | Main risk |
|---|---|---|
| Exploitation + defence on vulnerable apps (Juice Shop, DVWA) | **No** | If exposed: real compromise of the host, abuse reports, OCI tenancy suspension |
| Real-world scanner / bot traffic against a domain | **Yes** | Cost (pay-as-you-go), noisy logs, misconfiguration leading to compromise |

## Decision

Build the web layer in **two phases**, internal first. The owner chose this order on 2026-12-07.

### Phase A — internal DMZ (no public exposure) — IMPLEMENTED

- Two VMware segments, host-only, VMware DHCP off, **no host adapter**:
  - **VMnet5 = 192.168.60.0/24 `DMZ`** — WEB01 (Ubuntu 24.04.5, Docker): two ModSecurity v3 + OWASP CRS 4 nginx
    reverse proxies (`waf-juice` → OWASP Juice Shop on :80, `waf-dvwa` → DVWA on :443); apps on an internal Docker
    network without egress. GW01 `.254`.
  - **VMnet6 = 192.168.50.0/24 `ATTACK`** — KALI01 (Kali 2026.3), powered on only during exercises. GW01 `.254`.
- Firewall policy: [ADR-0010](ADR-0010-dmz-attack-firewall-policy.md) (ATTACK → WEB01 80/443 only; no internet for
  either segment except time-boxed, logged TEMP rules; WEB01 → SIEM01:9997; NTP and DNS only to GW01).
- Telemetry: ModSecurity audit log (JSON) + nginx access log → Splunk Universal Forwarder → SIEM01 index `web`;
  `auth.log` / `syslog` → index `os`; GW01 filter log via syslog (TCP 5514) → index `network`.
- WAF workflow: each WAF starts in **DetectionOnly**; attacks run; detections written; false positives tuned;
  then switch to blocking (`On`) and re-run attacks to prove prevention.

### Phase B — public decoy edge on sf-edge01 — NOT STARTED (separate approval)

- Public content is **not** a vulnerable app: a static site + low-interaction decoy endpoints
  (e.g. `/wp-login.php`, `/.env`, `/admin`) that only log, served by nginx + ModSecurity/CRS.
- OCI NSG: TCP 80/443 from 0.0.0.0/0 to sf-edge01 (new NSG `sf-nsg-web`; SSH NSG unchanged).
- DNS: one **subdomain** of the owner's domain (A record → edge IP), mail and other records untouched. Let's Encrypt TLS.
- Cloudflare proxy **off at first** (raw attacker IPs); optionally on later as a "with vs without edge WAF" experiment,
  origin locked to Cloudflare IP ranges.
- Log transport edge → SIEM01 over a **WireGuard tunnel initiated from the lab side** (GW01); NSG allows UDP 51820
  from the home /32 only. No Splunk port is exposed publicly. Overlay choice in its own ADR.
- Prerequisites still PENDING: domain name, DNS provider, whether the domain has MX records in use.

## Explicitly rejected

- Exposing Juice Shop / DVWA / any vulnerable app to the internet: compromise of the tenancy and OCI AUP risk.
- High-interaction honeypot (T-Pot) on sf-edge01: needs far more than 4 GB RAM.
- Attacking anything outside the lab or the owner's own edge (no third-party scanning).

## Consequences

- + Realistic purple-team loop (attack → log → detect → tune → prevent → re-test) with zero exposure.
- + Detection content maps to MITRE ATT&CK T1190 (exploit public-facing application) and T1046 / T1595
  (network service discovery / active scanning).
- − Host RAM pressure: SIEM01 8 + GW01 3 + WEB01 3 + KALI01 4 GB (+ DC01/WS01 later) → Kali on demand only.
- − Two more segments and two more rule sets to maintain.
- − Lab apps cannot be patched without opening a TEMP egress window (see ADR-0010).
- − Phase B would add a public attack surface on a pay-as-you-go tenancy: budget alert (€1) stays.

## Verification

Phase A — **VERIFIED 2026-12-08** ([SF-04 runbook](../runbooks/SF-04-web-dmz-lab.md), [evidence/SF-04](../../evidence/SF-04/README.md)):

| Check | Result |
|---|---|
| KALI01 → WEB01 80/443 | 200 (Juice Shop, DVWA) |
| KALI01 → WEB01:22, SIEM01:9997, GW01:443, internet | timeout; blocks in GW01 Live View with rule descriptions |
| WEB01 → internet (TEMP rule disabled) | timeout; app containers have no egress even when the host has |
| SQLi against DVWA (DetectionOnly) | 398 audit events, 28 CRS rules, status 200/302 — seen, not blocked |
| DVWA WAF `On` | SQLi test → 403, login page → 200; alert **SF-WEB-001** fired |
| Port scan KALI01 → WEB01 | 80/443 open, rest filtered; GW01 log = Splunk (1,677 = 1,677); alert **SF-NET-001** fired |
| XSS against Juice Shop | CRS 941xxx + 949110; false positive found and tuned; `On` → 403; no 403 in normal use; alert **SF-WEB-002** fired |

Phase B — PENDING.

## Revisit trigger

- Phase B is approved (domain details given), or
- RAM pressure forces a different placement, or
- a vulnerable app is ever needed with internet egress (would need its own ADR).
