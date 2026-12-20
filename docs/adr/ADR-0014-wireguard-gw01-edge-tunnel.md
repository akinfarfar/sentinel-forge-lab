# ADR-0014: WireGuard tunnel GW01 ↔ sf-edge01 for cloud-to-lab telemetry

- **Status:** Accepted
- **Date:** 2026-12-14
- **Deciders:** project owner
- **Related:** [ADR-0003](ADR-0003-a1-no-shielded-instance.md) (cloud edge), [ADR-0009](ADR-0009-web-attack-defense-layer.md)
  (Phase B logs via WireGuard), [ADR-0012](ADR-0012-wazuh-manager-only-to-splunk.md) (Wazuh manager);
  runbook [SF-03 WAZUH01](../runbooks/SF-03-wazuh01-manager.md), step 8.
  (ADR-0013 is reserved for the IoT segment draft.)

## Context

The cloud edge `sf-edge01` (OCI A1, public IP) should report to WAZUH01 (192.168.70.20) inside the home lab.
The lab sits behind two NATs (VMware NAT, home router) and must not be reachable from the internet. The manager's
ports 1514/1515 must not be published. ADR-0009 Phase B will later need the same path for web logs into SIEM01.

## Alternatives considered

1. **Port-forward 1514/1515 to WAZUH01.** Exposes the manager to the internet. Rejected.
2. **SSH reverse tunnel from WAZUH01 to the edge (autossh).** No new open port (uses the existing SSH allow from
   the home /32), but fragile, single-purpose and not reusable for Phase B. Rejected (owner decision 2026-12-14).
3. **WireGuard GW01 ↔ sf-edge01, GW01 initiates (chosen).**
4. **Wazuh manager in the cloud.** Moves the SIEM feed out of the lab and adds cost/RAM. Rejected.

## Decision

Option 3.

- Tunnel `10.200.0.0/30`: GW01 `10.200.0.1` (instance `wg-edge`), sf-edge01 `10.200.0.2` (`wg0`).
  The range does not overlap OCI `10.70.0.0/16`, the lab, WSL or Hyper-V networks.
- **GW01 initiates** to `<EDGE_PUBLIC_IP>:51820` with keepalive 25 s; the edge has **no Endpoint** for GW01, so the
  lab is never dialled from outside.
- **OCI:** new NSG `sf-nsg-wg` on the edge VNIC: ingress UDP 51820 from the home /32 only (stateful). The edge's own
  iptables gets one ACCEPT for UDP 51820 above its final REJECT.
- **Least reach, two layers:** edge `AllowedIPs = 10.200.0.1/32, 192.168.70.20/32` (crypto-routing: the edge cannot
  even address other lab hosts); GW01 *WireGuard (Group)* has one pass rule `EDGE01_WG → WAZUH01 : WAZUH_AGENT`
  (logged); everything else from the tunnel hits default deny (logged). No NAT; WAZUH01 ufw allows 1514/1515 from
  `10.200.0.2`.
- Private keys are generated where they are used and never leave the host (edge: file loaded by `PostUp`;
  GW01: in `config.xml`, so GW01 backups contain secrets and stay outside Git).

## Consequences

- Cloud agent 004 `sf-edge01` reports through the lab path; manager ports stay private.
- A compromised edge can reach exactly two TCP ports on WAZUH01 (same exposure as WEB01 in ADR-0012).
- If the home public IP changes, both the SSH and the WireGuard NSG rules must be updated (the tunnel stops; the
  lab is unaffected).
- Adding Phase B (edge → SIEM01:9997 mTLS) = add `192.168.70.10/32` to the edge's AllowedIPs plus one GW01 rule;
  needs its own approval.
- The OCI public IP and home IP are kept out of the repository (`<EDGE_PUBLIC_IP>`, `<HOME_PUBLIC_IP>/32`).
