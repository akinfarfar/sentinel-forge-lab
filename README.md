# Sentinel Forge

I built this lab to work the way a small SOC works: a segmented network behind one gateway, a Splunk SIEM fed
over authenticated pipelines, a Wazuh manager, a Windows endpoint with Sysmon, a web DMZ that gets attacked from
its own attack segment, and a cloud edge. Every change has a decision record, a runbook and dated evidence, and
the detections are tested by actually triggering them.

> Home-lab learning and portfolio project, not a production environment and not work experience. This is a
> curated public copy of a private working repository. Secrets, raw logs and host-specific details are kept out
> (see [SECURITY.md](SECURITY.md)).

![Lab in numbers](docs/img/stats.png)

## Architecture

![Sentinel Forge architecture](docs/img/architecture.png)

The diagrams are draw.io files; the sources are in [docs/diagrams/](docs/diagrams/).

| Segment | Network | Hosts | Purpose |
|---|---|---|---|
| SERVERS | 192.168.70.0/24 | SIEM01 (Splunk Enterprise 10.6), WAZUH01 (Wazuh 4.14 manager only) | SIEM and host telemetry |
| CLIENTS | 192.168.80.0/24 | WS01 (Windows 11, in-box Sysmon, Splunk UF) | Endpoint |
| MGMT | 192.168.90.0/24 | Admin host | Only segment that may manage GW01 |
| DMZ | 192.168.60.0/24 | WEB01 (ModSecurity + OWASP CRS in front of Juice Shop and DVWA) | Attack target, no internet egress |
| ATTACK | 192.168.50.0/24 | KALI01 | Purple-team source |
| OCI | 10.70.1.0/24 | sf-edge01 (Ubuntu 24.04 arm64, CIS 76 %) | Cloud edge, reports over WireGuard |

GW01 (OPNsense) routes and logs all traffic between segments. It resolves DNS over TLS to Quad9, because my ISP
rewrites plain UDP/53 answers upstream and that broke DNSSEC validation
([ADR-0008](docs/adr/ADR-0008-gw01-dns-over-tls.md)).

## Log pipelines

| Source | Transport | Authentication | Decision |
|---|---|---|---|
| GW01 firewall log | rsyslog over TLS, TCP 6514 | Client certificate, peer name pinned | [ADR-0011](docs/adr/ADR-0011-authenticated-log-transport.md) |
| WEB01 WAF and OS logs | Splunk Universal Forwarder, TCP 9997 | Mutual TLS, CN checked | [ADR-0011](docs/adr/ADR-0011-authenticated-log-transport.md) |
| WAZUH01 `alerts.json` | Splunk Universal Forwarder, TCP 9997 | Mutual TLS, CN checked | [ADR-0012](docs/adr/ADR-0012-wazuh-manager-only-to-splunk.md) |
| WS01 Security, System, PowerShell, Sysmon | Splunk Universal Forwarder, TCP 9997 | Mutual TLS, CN checked, `useACK` | [ADR-0016](docs/adr/ADR-0016-windows-endpoint-telemetry.md) |
| Wazuh agents (SIEM01, WEB01, GW01, sf-edge01) | Wazuh 1514/1515; the edge over WireGuard through GW01 | Enrollment password, per-agent key | [ADR-0012](docs/adr/ADR-0012-wazuh-manager-only-to-splunk.md), [ADR-0014](docs/adr/ADR-0014-wireguard-gw01-edge-tunnel.md) |

Forwarder certificates are signed by a lab CA whose key is kept offline on a USB stick. SIEM01 runs a default-deny
host firewall that admits each port only from its sender. Configs are in [infrastructure/](infrastructure/).

## Detections

Twelve Splunk rules, each fired at least once on a real test in the lab. Schedules, thresholds and known limits
are in [detection/README.md](detection/README.md).

| ID | Detects | Data |
|---|---|---|
| [SF-WEB-001](detection/splunk/SF-WEB-001-sqli-per-source.spl) / [002](detection/splunk/SF-WEB-002-xss-per-source.spl) | SQLi / XSS attempts per source | ModSecurity audit log |
| [SF-NET-001](detection/splunk/SF-NET-001-port-scan-from-lab.spl) | Port scan from the attack segment | OPNsense filterlog |
| [SF-NET-002](detection/splunk/SF-NET-002-blocked-egress-from-dmz.spl) | Any blocked connection from the DMZ, to the internet or to internal networks | OPNsense filterlog |
| [SF-WAZUH-001](detection/splunk/SF-WAZUH-001-wazuh-index-silent.spl) | Wazuh index silent | `tstats` on `index=wazuh` |
| [SF-WIN-001](detection/splunk/SF-WIN-001-local-admin-member-added.spl) | Member added to local Administrators (by SID, not name) | Security 4732 |
| [SF-WIN-002](detection/splunk/SF-WIN-002-windows-sensor-silent.spl) | Windows host stopped sending | `tstats` per host |
| [SF-WIN-003](detection/splunk/SF-WIN-003-encoded-powershell.spl) | Encoded PowerShell, any `-EncodedCommand` abbreviation, renamed binaries too | Sysmon 1, Security 4688 |
| [SF-WIN-004](detection/splunk/SF-WIN-004-discovery-burst.spl) | Three or more discovery tools from one parent process | Sysmon 1 |
| [SF-WIN-005](detection/splunk/SF-WIN-005-event-timestamps-ahead.spl) | Events stamped more than 5 minutes ahead of index time | 4 indexes |
| [SF-OPS-001](detection/splunk/SF-OPS-001-host-log-source-silent.spl) | A Linux host or the firewall stopped sending, each source against its own threshold | `tstats` + [lookup](detection/splunk/lookups/sf_expected_sources.csv) |
| [SF-5651-001](detection/splunk/SF-5651-001-access-log-archive-not-sealed.spl) | A day of the access log archive is missing, changed, unsigned or not copied | Signing status log |

The Windows rules select by index time, not event time. I changed that after proving that a 4732 sent late by a
stopped forwarder was never alerted on. SF-WIN-005 exists because of the second case below.

## Investigation reports

Two lab cases, written up the way I would hand them to a team lead: timeline, what the data proves, what it does
not, and what I changed afterwards. Both embed the Splunk screenshots they rely on.

- [SF-IR-001](docs/cases/SF-IR-001-web-dmz-attack.md): a web attack simulation against the DMZ. The WAF sat in
  DetectionOnly for the first 75 minutes, the biggest wave (sqlmap) raised no alert at all, and the alerts that did
  fire had no action configured. WEB01's daily blocked egress turned out to be Ubuntu call-home services, which I
  traced with `tcpdump` and `ss` instead of guessing. The last one was `snapd`, woken every hour by the Wazuh
  package inventory; once it was gone the baseline was zero and SF-NET-002 could go live.
- [SF-IR-002](docs/cases/SF-IR-002-ws01-detection-validation.md): a detection validation on WS01. Events stamped
  hours in the future pointed to a blind spot in the index-time rules: with `latest=now` a future-stamped event is
  never searched. I proved it with a controlled +2 h clock change, moved the range to `+1d`, added SF-WIN-005, and
  repeated the test. Both rules fired.

<table>
  <tr>
    <td><img src="docs/cases/img/SF-IR-002/14-ab-latest-now-0-rows.png" alt="Same search with latest=now returns 0 rows"><br><sub>SF-IR-002: the same search with <code>latest=now</code> finds nothing</sub></td>
    <td><img src="docs/cases/img/SF-IR-002/15-ab-latest-1d-1-row.png" alt="Same search with latest=+1d returns the event"><br><sub>with <code>latest=+1d</code> it finds the future-stamped 4732</sub></td>
  </tr>
  <tr>
    <td><img src="docs/img/splunk-triggered-alerts.png" alt="Splunk triggered alerts"><br><sub>Web and network rules firing during the DMZ test</sub></td>
    <td><img src="docs/img/gw01-lab-seg-rules.png" alt="GW01 lab segment firewall rules"><br><sub>GW01 lab segment policy (<a href="docs/adr/ADR-0006-lab-segment-firewall-policy.md">ADR-0006</a>)</sub></td>
  </tr>
</table>

## Access log archive

Turkish regulation makes anyone who offers shared internet access keep access logs for two years. I built that archive
for the client segment, which plays a guest network, and then tried to break it.

![From a client connection to the off-host copy](docs/img/access-log-archive.png)

| Attempt | Result | Stopped or caught by |
|---|---|---|
| Edit a sealed day | Refused | immutable flag |
| Remove the flag as root, then edit | Day marked as changed | hash and timestamp check |
| Delete the newest day with its manifest and timestamp | Check passes, alert fires | [SF-5651-001](detection/splunk/SF-5651-001-access-log-archive-not-sealed.spl) |
| Overwrite the off-host copy with the server's credential | HTTP 403 | bucket retention rule |
| Read the off-host copy with the same credential | HTTP 404 | write-only URL |
| Delete the copy as bucket admin | Blocked | bucket retention rule |

The third attempt is why the alert exists: a hash chain cannot show that its last link is gone. The first real day, 311 lines
from 2026-12-22, was restored on another machine from the bucket alone and verified. The retention rule is not locked, so
a cloud admin could still remove it, and FreeTSA would have to be replaced by a locally authorised provider for a client.
Decision and limits are in [ADR-0017](docs/adr/ADR-0017-tamper-evident-access-log-archive.md), the build is in the
[runbook](docs/runbooks/H3-access-log-archive.md).

<table>
  <tr>
    <td><img src="evidence/H3/screenshots/1222-1806-04-mac-beside-connection.png" alt="Splunk search with MAC, internal IP, destination IP and port"><br><sub>DHCP leases joined to firewall records: a MAC beside each connection</sub></td>
    <td><img src="evidence/H3/screenshots/1222-1907-08-admin-delete-blocked.png" alt="OCI console refuses to delete an archived object"><br><sub>Deleting an archived file as bucket admin</sub></td>
  </tr>
</table>

## Security check-up

In December 2026 I ran the lab through the same check-up I offer as a service: read-only scripts on every Linux
host, a read of the GW01 ruleset, scans from the attack segment, a lateral test from the DMZ and a read of the OCI
network rules. It produced 13 findings, each confirmed by two independent sources. The Wazuh API still accepted its
default credentials, a retired SSH key was still authorized on SIEM01 (its line ended in a CRLF, so my first `sed`
removed nothing), and WEB01 had not been patched since it was built because the DMZ has no internet egress. Nothing
alerted when WEB01 stopped sending logs for 47 minutes, which is why SF-OPS-001 exists: thresholds per source come from
a 24 hour gap analysis, and the live test fired 17 minutes after I stopped the forwarder. Five findings, all three
high ones included, are fixed and logged in [STATUS.md](STATUS.md); the rest are listed there as pending. The
screenshots are in [evidence/H2](evidence/H2/README.md).

![How SF-OPS-001 notices a server that stops sending logs, and its live test](docs/img/sf-ops-001.png)

## Other findings

rsyslog's OpenSSL driver accepted a client certificate with the wrong name even with a pinned peer; the negative
test only failed as it should after I switched to the GnuTLS driver
([ADR-0011](docs/adr/ADR-0011-authenticated-log-transport.md)). Splunk 10's bundled PostgreSQL listened on all
interfaces, which I found while writing the host firewall
([SF-04 transport hardening](docs/runbooks/SF-04-siem01-transport-hardening.md)). On the cloud edge, four of the
Wazuh SCA checks that still fail look like defects in the policy itself and three are arm64 limits, so I documented
every remaining failure instead of chasing the score
([ADR-0015](docs/adr/ADR-0015-edge-cis-baseline-and-exceptions.md)).

## How claims are labelled

Every claim is **VERIFIED** (command output or screenshot, dated), **DECIDED** (ADR), **PLANNED** or **PENDING**.
The full log is in [STATUS.md](STATUS.md); per-phase evidence tables and sanitized screenshots are in
[evidence/](evidence/README.md).

## Repository map

```text
docs/adr/          16 architecture decision records, each with alternatives and a revisit trigger
docs/runbooks/     build procedures: goal, command, expected output, verification, rollback
docs/diagrams/     draw.io sources of the diagrams
docs/cases/        investigation reports SF-IR-001 and SF-IR-002 with screenshots
detection/         Splunk SPL rules and their tuning notes
infrastructure/    sanitized live configs (SIEM01, WEB01, WAZUH01, WS01, GW01, sf-edge01)
evidence/          per-phase verification tables and screenshot indexes
STATUS.md          verified / decided / planned / pending
```

## Next

Active Directory (DC01) with WS01 joined to the domain, and notification actions for every alert.

## License

[MIT](LICENSE)
