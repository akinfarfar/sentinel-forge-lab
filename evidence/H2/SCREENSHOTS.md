# H2 screenshots

Taken during the security check-up and the fixes that followed, in time order (UTC). Public addresses and the cloud
compartment name are masked. The **Item** column points to the evidence index in [README.md](README.md).

| Time (UTC) | Item | Screenshot | Shows |
|---|---|---|---|
| 12-20 19:43 | B2 | [web01-log-gap-first-try](screenshots/1220-1943-b2-web01-log-gap-first-try.png) | first search for the WEB01 gap, five-minute counts |
| 12-20 19:45 | B2 | [web01-internal-only](screenshots/1220-1945-b2-web01-internal-only.png) | after the hang only Splunk's own logs kept arriving |
| 12-20 19:45 | B2 | [agent-stopped-events](screenshots/1220-1945-b2-agent-stopped-events.png) | Wazuh stop events of the last seven days: none for WEB01 |
| 12-20 20:32 | B4 | [gw01-firmware-p3](screenshots/1220-2032-b4-gw01-firmware-p3.png) | GW01 on 26.7.11p3, no updates left |
| 12-20 21:08 | Network | [nsg-ssh](screenshots/1220-2108-net-nsg-ssh.png) | SSH open from one source address |
| 12-20 21:08 | Network | [nsg-wireguard](screenshots/1220-2108-net-nsg-wireguard.png) | WireGuard open from one source address |
| 12-20 21:08 | Network | [subnet-security-list](screenshots/1220-2108-net-subnet-security-list.png) | the public subnet uses the default list only |
| 12-20 21:08 | N1 | [default-security-list](screenshots/1220-2108-n1-default-security-list.png) | ingress limited to two ICMP rules, egress open |
| 12-20 21:11 | Scan | [alerts-during-scan](screenshots/1220-2111-scan-alerts-during-scan.png) | SF-NET-001 at 20:50:01 and SF-NET-002 at 20:55:01 |
| 12-21 15:43 | B2 | [coverage-24h](screenshots/1221-1543-b2-coverage-24h.png) | hosts and indexes seen in 24 hours |
| 12-21 15:44 | B2 | [gap-baseline-24h](screenshots/1221-1544-b2-gap-baseline-24h.png) | longest silence per host and index |
| 12-21 15:51 | B2 | [expected-sources-lookup](screenshots/1221-1551-b2-expected-sources-lookup.png) | lookup with the allowed silence per source |
| 12-21 15:51 | B2 | [ghost-host-test](screenshots/1221-1551-b2-ghost-host-test.png) | a host that does not exist is reported as silent |
| 12-21 15:51 | B2 | [sf-ops-001-edit-alert](screenshots/1221-1551-b2-sf-ops-001-edit-alert.png) | alert settings |
| 12-21 15:51 | B2 | [sf-ops-001-rest](screenshots/1221-1551-b2-sf-ops-001-rest.png) | the saved settings read back over REST |
| 12-21 16:20 | B2 | [sf-ops-001-audit](screenshots/1221-1620-b2-sf-ops-001-audit.png) | alert_fired record in the audit index |
| 12-21 16:25 | B2 | [sf-ops-001-triggered](screenshots/1221-1625-b2-sf-ops-001-triggered.png) | the alert at 16:10:01 |
| 12-21 16:25 | B2 | [sf-ops-001-scheduler-runs](screenshots/1221-1625-b2-sf-ops-001-scheduler-runs.png) | scheduler runs every five minutes around the test |
| 12-21 16:25 | B2 | [web01-source-back](screenshots/1221-1625-b2-web01-source-back.png) | WEB01 sending again |
| 12-21 16:40 | B3 | [snapshot-pre-patch](screenshots/1221-1640-b3-snapshot-pre-patch.png) | snapshot before patching |
| 12-21 16:40 | B3 | [temp-egress-enabled](screenshots/1221-1640-b3-temp-egress-enabled.png) | temporary egress rule on |
| 12-21 16:40 | B3 | [temp-egress-disabled](screenshots/1221-1640-b3-temp-egress-disabled.png) | the same rule off again |
| 12-21 16:43 | B3 | [egress-block-pass-block](screenshots/1221-1643-b3-egress-block-pass-block.png) | firewall log: block, pass, block |
