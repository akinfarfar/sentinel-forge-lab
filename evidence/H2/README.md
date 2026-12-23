# Evidence: H2 security check-up

Command output and screenshots reviewed 2026-12-20 and 2026-12-21 (UTC). The check-up covered SIEM01, WAZUH01, WEB01,
GW01 and sf-edge01; the results are logged in [STATUS.md](../../STATUS.md). The screenshots are indexed in
[SCREENSHOTS.md](SCREENSHOTS.md). Items without one were reviewed as command output, which stays outside Git.

| Item | What was found or checked | Result | Time |
|---|---|---|---|
| B1 | Wazuh API accepted its default credentials | Both passwords changed, API bound to 127.0.0.1, defaults return 401 | 12-20 20:19 |
| B2 | WEB01 stopped sending logs for 47 minutes and nothing alerted | [SF-OPS-001](../../detection/splunk/SF-OPS-001-host-log-source-silent.spl); live test: forwarder stopped 15:52:59, alert 16:10:01 | 12-20 18:52, 12-21 16:10 |
| B3 | WEB01 had not been patched since it was built | 60 security updates in a logged egress window, reboot | 12-21 16:27 to 16:43 |
| B4 | GW01 two patch releases behind | 26.7.11p1 to 26.7.11p3 | 12-20 20:32 |
| B9 | Retired SSH key still authorized on SIEM01 | Line removed, old key refused | 12-21 |
| N1 | sf-edge01 has unrestricted egress in the cloud rules | Informational, open | 12-20 21:08 |
| Network | Cloud ingress: SSH and WireGuard from one address, two ICMP types from elsewhere | As intended | 12-20 21:08 |
| Scan | Scan from ATTACK and lateral test from the DMZ | SF-NET-001 and SF-NET-002 fired | 12-20 20:50 to 20:55 |
