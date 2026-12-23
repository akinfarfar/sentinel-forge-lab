# Architecture Decision Records

One file per decision: `ADR-NNNN-short-title.md`, numbered in the order decisions are accepted.
Copy [ADR-0000-template.md](ADR-0000-template.md) to start a new one.

A decision is never edited away: if it changes, write a new ADR and mark the old one `Superseded by ADR-NNNN`.

| ADR | Title | Status | Date |
|---|---|---|---|
| [0001](ADR-0001-vm-disk-placement.md) | VM disk placement across SSD and HDD | Accepted | 2026-12-04 |
| [0002](ADR-0002-keep-hyperv-vbs.md) | Keep Hyper-V / VBS enabled alongside VMware | Accepted | 2026-12-04 |
| [0003](ADR-0003-a1-no-shielded-instance.md) | Run the OCI A1 cloud edge without Shielded Instance | Accepted | 2026-12-05 |
| [0004](ADR-0004-lab-network-segmentation.md) | Segment the VMware lab into host-only networks routed by GW01 | Accepted | 2026-12-06 |
| [0005](ADR-0005-gw01-opnsense.md) | Use OPNsense for the lab gateway GW01 | Accepted | 2026-12-06 |
| [0006](ADR-0006-lab-segment-firewall-policy.md) | Firewall policy for the lab segments (SERVERS, CLIENTS) | Accepted | 2026-12-06 |
| [0007](ADR-0007-splunk-centric-siem.md) | Splunk Enterprise as the central SIEM; Wazuh as a feeder | Accepted | 2026-12-06 |
| [0008](ADR-0008-gw01-dns-over-tls.md) | GW01 resolves DNS over TLS (Quad9) because upstream UDP/53 is intercepted | Accepted | 2026-12-06 |
| [0009](ADR-0009-web-attack-defense-layer.md) | Web attack-and-defense layer (internal DMZ first, public decoy edge second) | Accepted | 2026-12-07 |
| [0010](ADR-0010-dmz-attack-firewall-policy.md) | Firewall policy for the DMZ and ATTACK segments | Accepted | 2026-12-07 |
| [0011](ADR-0011-authenticated-log-transport.md) | Mutually authenticated TLS for all log transport into SIEM01 | Accepted | 2026-12-09 |
| [0012](ADR-0012-wazuh-manager-only-to-splunk.md) | Wazuh manager only on WAZUH01, alerts to Splunk over the existing mTLS pipeline | Accepted | 2026-12-13 |
| [0014](ADR-0014-wireguard-gw01-edge-tunnel.md) | WireGuard tunnel GW01 ↔ sf-edge01 for cloud-to-lab telemetry (0013 reserved: IoT draft) | Accepted | 2026-12-14 |
| [0015](ADR-0015-edge-cis-baseline-and-exceptions.md) | CIS baseline for the cloud edge sf-edge01 and its documented exceptions | Accepted | 2026-12-14 |
| [0016](ADR-0016-windows-endpoint-telemetry.md) | Windows endpoint telemetry from WS01 (UF, in-box Sysmon, classic event format) | Accepted | 2026-12-15 |
| [0017](ADR-0017-tamper-evident-access-log-archive.md) | Tamper-evident archive for client access logs (5651 demo) | Accepted | 2026-12-22 |

## Expected upcoming decisions (topics only, not yet written)

Hybrid VMware + OCI + Pi architecture; private tunnel and trust
boundaries; telemetry routing and canonical schema; retention / buffer / replay; patch policy and approvals;
detection backend and CI; AI model and evaluation; public Service Desk exposure; data privacy and evidence release.
They receive numbers when they are accepted.
