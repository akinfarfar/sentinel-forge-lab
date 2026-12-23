# ADR-0017: Tamper-evident archive for client access logs

- **Status:** Accepted
- **Date:** 2026-12-22
- **Deciders:** project owner
- **Related:** [ADR-0006](ADR-0006-lab-segment-firewall-policy.md) (`LAB_SEG` rules), [ADR-0011](ADR-0011-authenticated-log-transport.md)
  (syslog TLS); runbook [H3 access log archive](../runbooks/H3-access-log-archive.md); files in
  [infrastructure/siem01/sf5651/](../../infrastructure/siem01/sf5651/); alert
  [SF-5651-001](../../detection/splunk/SF-5651-001-access-log-archive-not-sealed.spl).

## Context

The Turkish regulation on shared internet access (Official Gazette 30035, 2017-04-11, issued under Law 5651) requires access
logs to be kept for two years: internal IP, start and end time, MAC, destination IP and port. Providers that charge for access
must also store a daily value that confirms the logs' accuracy, integrity and confidentiality. The lab had none of this: SIEM01 kept GW01 syslog for 14 days, CLIENTS
used static addresses (no IP–MAC record), and the general egress rule did not log. The WAN log shows only the post-NAT
address. The goal is a working demonstration on the CLIENTS segment, which stands in for a guest network.

## Alternatives considered

| Topic | Rejected | Why |
|---|---|---|
| Source of connections | WAN pass log | Source is always GW01's WAN address after NAT |
| Archive | Longer logrotate on `/var/log/remote` | Mixes all GW01 logs, compresses and renames files, nothing proves integrity |
| Integrity | SHA-256 next to the file | Whoever edits the file recomputes the hash |
| Off-host copy | WAZUH01 | Root there can still delete; same physical host |
| Off-host copy | USB disk by hand | Forgotten weeks are unprotected |
| Bucket credential | API key on SIEM01 | Could read, and with a wrong policy delete |

## Decision

1. A logged pass rule for CLIENTS sits in the `LAB_SEG` group directly above the general egress rule. Dnsmasq serves DHCP on
   CLIENTS only; WS01 keeps .10 by reservation.
2. rsyslog on SIEM01 writes the CLIENTS inbound pass records and DHCP messages to `/var/log/sf5651/raw/<UTC day>.log`, in
   addition to the normal per-program files.
3. After each UTC day, a manifest records size, line count, SHA-256 and the SHA-256 of the previous manifest. The manifest gets an
   RFC 3161 timestamp. Files get the immutable flag. Only a hash leaves the host for the timestamp.
4. Raw file, manifest and timestamp are copied to an OCI bucket with a **2-year time-bound retention rule**. SIEM01 holds a
   write-only pre-authenticated URL.
5. Every sealed day is also logged to Splunk, and SF-5651-001 compares Splunk, disk and bucket.

## Consequences

- The chain alone does not notice when the **newest** day is deleted with its manifest and timestamp (proven in the tamper test).
  Decision 5 exists for that case. Splunk runs on SIEM01, so an attacker with root there could remove both; the bucket copy
  is what survives.
- The current day is editable until it is sealed. With the lab off at midnight UTC, sealing waits for the next boot.
- The retention rule is **not locked**: a tenancy administrator can delete it. Locking is irreversible after 14 days and needs a separate decision.
- A stolen bucket URL can add objects, not change or read existing ones. The URL expires 2027-12-12 and must be renewed before that.
- A client whose MAC changes (randomised MAC) still gets a record, but the MAC no longer identifies the device.
- Not covered: user identification (SMS), content filtering, post-NAT source port, load.
- FreeTSA is a lab choice. For a client in Turkey: a locally authorised timestamp provider, and storage inside the country
  because regular transfer abroad needs its own legal basis. The regulation text was read on a secondary site; check the official text first.
