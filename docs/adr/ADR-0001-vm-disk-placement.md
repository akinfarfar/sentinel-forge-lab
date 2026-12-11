# ADR-0001: VM disk placement across SSD and HDD

- **Status:** Accepted
- **Date:** 2026-12-04
- **Deciders:** project owner

## Context

The planned lab needs up to ~330 GB of thin-provisioned virtual disk plus snapshots, ISOs and backups.
The host has one fast NVMe SSD (C:, ~138.9 GiB free after cleanup) and one slow 5400 rpm HDD split into
D: (~218 GiB free) and E: (~235 GiB free). (The dated host baseline is kept in the private working repository.)
The host OS and applications also live on C:, so it cannot hold everything.

Disk-latency-sensitive workloads: SF-SIEM01 (Wazuh indexer, heavy random I/O) and SF-DC01 (AD database, logon latency).

## Alternatives considered

1. **Everything on the HDD** — plenty of space, but the indexer and DC would be slow; I/O contention on one spindle.
2. **Everything on the SSD** — fast, but does not fit and would starve the host OS.
3. **Split by I/O sensitivity** — latency-critical VMs on SSD, the rest on HDD.

## Decision

- **C: (SSD):** SF-SIEM01 and SF-DC01 virtual disks, thin-provisioned.
- **E: (HDD):** SF-GW01, SF-LNX01, SF-OPS01, SF-WS01 virtual disks, ISO images and backups.
- **Guardrail:** keep **at least 40 GB free on C:** at all times.
- **First fallback** if C: gets tight: the owner moves large non-lab data from C: to D:.

## Why

Puts the two I/O-heavy services on the fast disk while keeping total SSD use bounded; the HDD absorbs
capacity-heavy, latency-tolerant data.

## Consequences

- Thin disks grow over time; free space must be checked before snapshots, Windows updates and index growth.
- Snapshots of SSD VMs also consume SSD space — keep them short-lived.
- HDD VMs will boot and patch slower; run heavy jobs sequentially.
- Backups on the same physical machine are not off-site backups.

## Evidence

- Host baseline 2026-12-04 (disk types, free space, health).

## Revisit trigger

- C: free space drops below 40 GB, or
- measured disk latency on HDD VMs blocks normal work, or
- hardware changes (new SSD).
