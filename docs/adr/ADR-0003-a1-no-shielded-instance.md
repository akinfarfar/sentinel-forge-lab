# ADR-0003: Run the OCI A1 cloud edge without Shielded Instance

- **Status:** Accepted
- **Date:** 2026-12-05
- **Deciders:** project owner

## Context

The cloud edge `sf-edge01` runs on OCI shape `VM.Standard.A1.Flex` (Ampere ARM64, Always Free eligible).
On the Create Instance page for this shape, **Shielded instance** (Secure Boot, Measured Boot, vTPM) and
**Confidential computing** were not offered as compatible options; both were left **Disabled**.
Switching to an x86 shape that supports shielded instances would leave the Always Free A1 allocation and add cost.

## Alternatives considered

1. **Use A1.Flex without shielded instance** — stays within Always Free, ARM64 as planned; no hardware-rooted boot integrity.
2. **Use a shielded-capable x86 shape** — Secure/Measured Boot + vTPM available; billed, smaller free allowance, changes the ARM64 plan.
3. **Postpone the cloud edge** — no risk, but blocks SF-01 and all later cloud telemetry work.

## Decision

Run `sf-edge01` on A1.Flex with Shielded instance and Confidential computing **disabled**, and compensate with
access and host-hardening controls.

## Why

Cost and the planned ARM64 design outweigh boot-integrity protection for a small, single-purpose lab edge
whose exposure is limited to SSH from one address.

## Consequences

**Accepted risk:** no hardware-rooted boot integrity; a bootkit or tampered boot chain would not be detected by the platform.

Mitigations in place (VERIFIED 2026-12-05, see [SF-01 runbook](../runbooks/SF-01-oci-edge.md)):

- SSH reachable only from `<HOME_IP>/32` via NSG `sf-nsg-ssh`; the subnet's default security list has **no** SSH rule.
- Key-only authentication (ED25519 key with passphrase), `PermitRootLogin no`, `MaxAuthTries 3`.
- `unattended-upgrades` enabled for security updates.
- Instance metadata service restricted to v2 (authorization header required).

Mitigation planned (PLANNED):

- Wazuh agent with file integrity monitoring (FIM) on boot/system paths once SF-SIEM01 exists.

## Evidence

- Create Instance review screen showing shielded instance / confidential computing disabled (`evidence/SF-01/`, kept outside Git if it contains identifiers).

## Revisit trigger

- OCI offers Shielded instance (or equivalent measured boot) for A1.Flex, or
- the edge starts hosting a public-facing service beyond SSH, or
- FIM / integrity alerts suggest boot-chain tampering.
