# Sentinel Forge

A segmented SOC lab I build, attack and defend end to end: gateway, SIEM, a web DMZ, an attack segment,
encrypted log pipelines and Splunk detections, with every step backed by a decision record and command-output evidence.

> Home-lab learning and portfolio project, not a production environment. This is a curated public copy of a
> private working repository; secrets, raw logs and host-specific details are kept out (see [SECURITY.md](SECURITY.md)).

![Lab in numbers](docs/img/stats.png)

## Architecture

![Sentinel Forge architecture](docs/img/architecture.png)

| Segment | Network | Hosts | Purpose |
|---|---|---|---|
| SERVERS | 192.168.70.0/24 | SIEM01 (Splunk Enterprise) | Central SIEM |
| CLIENTS | 192.168.80.0/24 | WS01, LNX01 (planned) | Endpoints |
| MGMT | 192.168.90.0/24 | Admin host | Only segment that may manage GW01 |
| DMZ | 192.168.60.0/24 | WEB01 (ModSecurity + OWASP CRS → Juice Shop, DVWA) | Attack target, no egress |
| ATTACK | 192.168.50.0/24 | KALI01 | Purple-team source |

All inter-segment traffic is routed and logged by **GW01 (OPNsense)**. GW01 resolves DNS over TLS to Quad9
([ADR-0008](docs/adr/ADR-0008-gw01-dns-over-tls.md)); a cloud edge runs on OCI Always Free ([SF-01 runbook](docs/runbooks/SF-01-oci-edge.md)).

## Detections

| ID | Detects | Data | ATT&CK | Live test |
|---|---|---|---|---|
| [SF-WEB-001](detection/splunk/SF-WEB-001-sqli-per-source.spl) | SQL injection attempts per source | ModSecurity audit log | T1190 | Fired 2026-12-08 |
| [SF-WEB-002](detection/splunk/SF-WEB-002-xss-per-source.spl) | XSS attempts per source | ModSecurity audit log | T1190 | Fired 2026-12-08 |
| [SF-NET-001](detection/splunk/SF-NET-001-port-scan-from-lab.spl) | Port scan from the attack segment | OPNsense filterlog | T1046 | Fired 2026-12-08 |

Thresholds, schedules and known blind spots are in [detection/README.md](detection/README.md).

![Splunk triggered alerts](docs/img/splunk-triggered-alerts.png)

## Log pipelines

| Source | Transport | Authentication | Decision |
|---|---|---|---|
| GW01 firewall log | rsyslog over TLS, TCP 6514 | Client certificate, peer name pinned | [ADR-0011](docs/adr/ADR-0011-authenticated-log-transport.md) |
| WEB01 WAF and OS logs | Splunk Universal Forwarder, TCP 9997 | Mutual TLS, CN checked | [ADR-0011](docs/adr/ADR-0011-authenticated-log-transport.md) |

SIEM01 runs a default-deny host firewall that admits each port only from its one sender.
Configs: [infrastructure/siem01](infrastructure/siem01/README.md), [infrastructure/web01](infrastructure/web01/README.md).

## Findings worth reading

- **ISP-side DNS interception broke DNSSEC.** Plain UDP/53 answers were rewritten upstream, so the validating
  resolver returned SERVFAIL. Proven with UDP vs TCP comparison and packet capture; fixed with DNS over TLS.
  [ADR-0008](docs/adr/ADR-0008-gw01-dns-over-tls.md)
- **A TLS driver silently skipped peer-name checks.** rsyslog's OpenSSL driver accepted a client certificate with
  the wrong name; switching to the GnuTLS driver made the negative test fail as it should.
  [ADR-0011](docs/adr/ADR-0011-authenticated-log-transport.md)
- **Splunk's bundled PostgreSQL listened on all interfaces.** Found during host-firewall hardening and closed by
  default-deny. [SF-04 transport hardening](docs/runbooks/SF-04-siem01-transport-hardening.md)

## Evidence

<table>
  <tr>
    <td><img src="docs/img/gw01-lab-seg-rules.png" alt="GW01 lab segment firewall rules"><br><sub>GW01 lab segment policy (<a href="docs/adr/ADR-0006-lab-segment-firewall-policy.md">ADR-0006</a>)</sub></td>
    <td><img src="docs/img/sf-net-001-trigger-history.png" alt="SF-NET-001 trigger history"><br><sub>SF-NET-001 fired on a live scan</sub></td>
  </tr>
</table>

Every claim is labelled **VERIFIED** (command output or screenshot, dated), **DECIDED** (ADR), **PLANNED** or
**PENDING**. The full log is in [STATUS.md](STATUS.md); per-phase evidence tables are in [evidence/](evidence/README.md).

## Repository map

```text
docs/adr/          11 architecture decision records, each with alternatives and a revisit trigger
docs/runbooks/     step-by-step build procedures: goal, command, expected output, verification, rollback
detection/         Splunk SPL rules with ATT&CK mapping
infrastructure/    sanitized live configs (SIEM01 TLS receivers, WEB01 WAF tuning and forwarder)
evidence/          per-phase verification tables
STATUS.md          verified / decided / planned / pending
```

## Next

Active Directory (DC01) and Windows endpoint telemetry into Splunk, then Microsoft Sentinel (KQL) for the same detections.

## License

[MIT](LICENSE)
