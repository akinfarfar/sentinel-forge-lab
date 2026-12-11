# ADR-0007: Splunk Enterprise as the central SIEM; Wazuh as a feeder

- **Status:** Accepted
- **Date:** 2026-12-06
- **Deciders:** project owner

## Context

The original plan (README scope, ADR-0005) named Wazuh as the SIEM on SIEM01. Before building SIEM01 the choice was
reopened, because the SIEM is the part of the lab that the rest of the work (detections, dashboards, SOAR) is written
against and is expensive to change later.

Facts that drove the decision:

- The owner has **already built projects with Wazuh and Elastic**; a third Wazuh/Elastic stack adds little new skill.
- SOC job postings reviewed by the owner mostly ask for **Splunk** (SPL), **Microsoft Sentinel** (KQL) or **QRadar**.
  An earlier Splunk project was very small.
- Host RAM is 32 GB (31.85 GiB usable); every VM must fit
  next to Windows itself.
- Splunk offers a free **Developer Personal License** (10 GB/day, renewable) that allows Enterprise features in a lab.

## Alternatives considered

1. **Wazuh all-in-one (manager + indexer + dashboard)** as the SIEM — known stack, open source; repeats past work,
   OpenSearch-based search instead of a language employers ask for.
2. **Elastic (ELK) SIEM** — strong, but also already covered in past projects; heavy on RAM.
3. **QRadar Community Edition** — matches job postings; very heavy (large RAM/disk floor), dated CE, slow to rebuild.
   **Rejected.**
4. **Microsoft Sentinel only** — cloud cost, and the lab's value is local telemetry; kept for a later phase.
5. **Splunk Enterprise as the central SIEM, Wazuh manager only as a feeder** — SPL skills, Splunk apps/CIM, Wazuh's
   rule engine and FIM kept without running a second search stack.

## Decision

Option 5.

| Component | Role | Sizing / placement |
|---|---|---|
| **SIEM01** | Splunk Enterprise (indexer + search head, single instance), Ubuntu 24.04 | 4 vCPU, 8 GB, 80 GB on the SSD (ADR-0001), VMnet2 `192.168.70.10/24`, gateway/DNS `.70.254` |
| **WAZUH01** | Wazuh **manager only** (no indexer, no dashboard); alerts forwarded to Splunk | 2 vCPU, 3–4 GB, HDD (ADR-0001) |
| Windows hosts | Splunk Universal Forwarder (+ Sysmon) | — |
| Linux / GW01 | Wazuh agent → WAZUH01 → Splunk; syslog → Splunk | — |
| Microsoft Sentinel (KQL) | Later phase, same detections ported | — |

- Use the **stable Wazuh 4.x** line (5.0 was a release candidate at decision time).
- License: **Splunk Developer Personal License**, 10,240 MB/day, granted 2026-12-06, **valid until 2027-06-04**
  (renewal can be requested in the 10 days before expiry → reminder 2027-05-25).
  The license file is kept **outside the repository** (secrets folder on the HDD); it is never committed.

RAM budget (GB, planned concurrent VMs):

| GW01 | SIEM01 | WAZUH01 | DC01 | WS01 | Total | Left for host |
|---|---|---|---|---|---|---|
| 3 | 8 | 4 | 4 | 4 | **23** | ~9 |

LNX01 and OPS01 run only when needed, or with others suspended.

## Why

Splunk gives the most employable skill (SPL, data onboarding, CIM, dashboards) on top of skills the owner already
has; keeping Wazuh as a feeder preserves its agent, FIM and rule set without the RAM cost of a second indexer.
QRadar's resource floor does not fit the 32 GB host.

## Consequences

- Splunk is proprietary: the license must be renewed every 6 months; if renewal fails, Splunk falls back to the Free
  license (500 MB/day, no authentication, no alerting) → plan exports/backups of apps and configuration.
- Wazuh's own dashboard is not available; Wazuh alerts are searched in Splunk (field mapping work needed).
- 10 GB/day is far above expected lab volume; ingestion must still be watched (noisy Sysmon / firewall logs).
- README "Scope" and later runbooks refer to Splunk for search, detections and dashboards.
- `os-wazuh-agent` on GW01 (ADR-0005) still applies; GW01 syslog may also go directly to Splunk.

## Evidence

- Splunk 10.6.2.5 installed and licensed on SIEM01 — VERIFIED 2026-12-06,
  [SF-03 runbook](../runbooks/SF-03-siem01-splunk.md), steps 10–13.
- WAZUH01, Universal Forwarders: PLANNED.

## Revisit trigger

- The Developer license is not renewed, or its terms change, or
- measured RAM use on the host leaves less than ~4 GB free with the planned VMs running, or
- the target role changes (e.g. Sentinel-first job market).
