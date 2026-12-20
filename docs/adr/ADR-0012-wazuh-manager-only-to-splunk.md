# ADR-0012: Wazuh manager only on WAZUH01, alerts to Splunk over the existing mTLS pipeline

- **Status:** Accepted
- **Date:** 2026-12-13
- **Deciders:** project owner
- **Related:** [ADR-0007](ADR-0007-splunk-centric-siem.md) (Splunk-centric SIEM, Wazuh as a feeder),
  [ADR-0011](ADR-0011-authenticated-log-transport.md) (mutual TLS into SIEM01),
  [ADR-0010](ADR-0010-dmz-attack-firewall-policy.md) (DMZ policy, one rule added here);
  runbook [SF-03 WAZUH01](../runbooks/SF-03-wazuh01-manager.md)

## Context

ADR-0007 made Splunk the SIEM and Wazuh a feeder for host telemetry (agent log analysis, FIM, SCA, rootcheck).
A full Wazuh stack (manager + indexer + dashboard) would duplicate Splunk's storage and search, cost several GB
of RAM on a 32 GB host that already runs GW01, SIEM01, WEB01 and KALI01, and add one more web UI to harden.
The host showed CPU starvation (RCU stalls) while WAZUH01 was being built, so memory and CPU matter.

Questions to settle: which Wazuh line, which components, how alerts reach Splunk, how agents enroll, and how
agents in other segments reach the manager.

## Alternatives considered

1. **Full Wazuh stack (indexer + dashboard).** Two SIEMs to feed, tune and patch; ~8 GB+ RAM. Rejected.
2. **Wazuh 5.0.** Still release-candidate on 2026-12-11. Rejected for now; revisit when GA.
3. **Manager → Splunk via Filebeat / HEC.** Needs a new listener (HEC 8088) or a Logstash/Filebeat hop with its own
   TLS story. Rejected: a Universal Forwarder already has the hardened 9997 mTLS path (ADR-0011).
4. **Manager syslog output → rsyslog 6514.** Possible, but loses the full JSON alert body and adds a second
   parsing path. Rejected.
5. **Manager only, UF ships `alerts.json` over 9997 mTLS (chosen).**

## Decision

Option 5.

- **WAZUH01:** Ubuntu 24.04.5, 2 vCPU / 4 GB / 50 GB on the HDD (ADR-0001), SERVERS 192.168.70.20.
  `wazuh-manager` **4.14.11-1** from `packages.wazuh.com/4.x/apt` (repo key fingerprint
  `0DCF CA55 47B1 9D2A 6099 5060 96B3 EE5F 2911 1145`, checked over two independent network paths),
  **pinned and `apt-mark hold`**. Upgrades are deliberate: manager first, agents after
  (an agent must never be newer than its manager).
- **Transport to Splunk:** Splunk UF 10.6.2.5 on WAZUH01 monitors `/var/ossec/logs/alerts/alerts.json` →
  index `wazuh` (5 GB, 90 days), sourcetype `wazuh:alerts`. Same mTLS pattern as WEB01: client key generated on
  WAZUH01, CSR signed by the **offline** lab CA (first use of the USB signing flow), client CN `wazuh01-uf` added to
  SIEM01's `sslCommonNameToCheck`. UF user `splunkfwd` is in group `wazuh` (read-only access to alerts).
- **Enrollment:** `authd` with `use_password` (password in `authd.pass`, 640 `root:wazuh`, value only in the
  password manager). Agents get `WAZUH_MANAGER` and `WAZUH_AGENT_NAME` at install time.
- **Network:** per-agent source rules on WAZUH01 ufw for 1514/1515; API 55000 has no allow rule.
  WEB01 (DMZ) needs a GW01 rule: **DMZ pass TCP `WEB01` → `WAZUH01` port `WAZUH_AGENT` (1514, 1515), logged**,
  placed above the DMZ block rules. This is a narrow exception to ADR-0010 ("DMZ → private nets blocked"),
  approved by the owner on 2026-12-13.
- **Agents now:** SIEM01 (001), WEB01 (002). Later: GW01 (`os-wazuh-agent`), sf-edge01 over WireGuard.

## Consequences

- One search UI (Splunk) for web, network, OS and Wazuh data; Wazuh rules and decoders stay on the manager.
- No Wazuh dashboard: agent management is CLI only (`agent_control`, `manage_agents`).
- Agent traffic 1514/1515 is **not** inside the lab mTLS scheme: Wazuh uses its own per-agent AES key after
  enrollment; enrollment itself is TLS with a password but **without** manager certificate verification
  (agent-side CA verification is a possible hardening step).
- A DMZ host can now open TCP to one SERVERS host on two ports. If WEB01 is compromised, the attacker can talk
  to `wazuh-remoted`/`wazuh-authd`. Accepted; mitigations: source-restricted ufw, enrollment password, manager
  patched on release.
- Wazuh repository GPG key expires **2027-05-15** → apt will refuse updates after that until the new key is fetched
  and its fingerprint checked again.
- Splunk timestamps come from the alert's own `timestamp` field (milliseconds). End-to-end lag is ~1–3 s;
  small negative values are expected because `_indextime` has whole-second resolution
  (clocks checked: both hosts within ±10 ms of NTP).

## Revisit when

- Wazuh 5.x is GA, or 4.x leaves support.
- RAM pressure: consider moving WAZUH01 to the cloud edge.
- An agent in a new segment is added (each one needs its own GW01 rule decision).

## Addendum 2026-12-13: GW01 agent

GW01 enrolled as agent 003 with `os-wazuh-agent`. Every manager-to-agent command path is **off** on the gateway
(active response, Wazuh remote commands, logcollector remote commands): a compromised WAZUH01 must not be able to
change firewall state. Automated blocking on GW01 would need its own ADR.
