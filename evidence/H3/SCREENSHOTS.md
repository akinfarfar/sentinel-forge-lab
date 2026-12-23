# H3 screenshots

Taken while the archive was built and tested, in time order (UTC). MAC addresses are masked except the last octet.
The **Item** column points to the evidence index in [README.md](README.md).

| Time (UTC) | Item | Screenshot | Shows |
|---|---|---|---|
| 12-22 15:55 | 1 | [gw01-services](screenshots/1222-1555-01-gw01-services.png) | GW01 service list, Dnsmasq DNS/DHCP running |
| 12-22 15:55 | 1 | [gw01-sourcetypes](screenshots/1222-1555-01-gw01-sourcetypes.png) | GW01 logs in Splunk in 24 hours: firewall log and syslog |
| 12-22 15:59 | 1 | [pass-log-by-interface](screenshots/1222-1559-01-pass-log-by-interface.png) | before the change, 7 days: outbound WAN rows carry only the translated address |
| 12-22 18:02 | 2 | [clients-logged-rule](screenshots/1222-1802-02-clients-logged-rule.png) | the logged CLIENTS rule above "Internet egress" |
| 12-22 18:02 | 2 | [clients-rule-form](screenshots/1222-1802-02-clients-rule-form.png) | the new CLIENTS egress rule with logging on |
| 12-22 18:02 | 3 | [dhcp-range](screenshots/1222-1802-03-dhcp-range.png) | DHCP range for CLIENTS, .100 to .150 |
| 12-22 18:02 | 2 | [ws01-connections](screenshots/1222-1802-02-ws01-connections.png) | connections from 192.168.80.10 after the rule |
| 12-22 18:06 | 4 | [mac-beside-connection](screenshots/1222-1806-04-mac-beside-connection.png) | MAC, internal IP, destination IP and port in one row |
| 12-22 18:06 | 3 | [reservation-colon-mac](screenshots/1222-1806-03-reservation-colon-mac.png) | WS01 reservation, MAC entered with colons |
| 12-22 18:22 | 7 | [status-log-fields](screenshots/1222-1822-07-status-log-fields.png) | signing status log in Splunk with its fields |
| 12-22 18:22 | 7 | [save-as-alert](screenshots/1222-1822-07-save-as-alert.png) | saving SF-5651-001 |
| 12-22 18:47 | 7 | [missing-day-row](screenshots/1222-1847-07-missing-day-row.png) | alert search on the test archive: Splunk knows a day that is gone from disk |
| 12-22 18:51 | 7 | [alert-fired](screenshots/1222-1851-07-alert-fired.png) | SF-5651-001 fired at 18:50:03 |
| 12-22 18:51 | 7 | [real-base-0-rows](screenshots/1222-1851-07-real-base-0-rows.png) | back on the real archive: 0 rows |
| 12-22 19:02 | 8 | [retention-rule-form](screenshots/1222-1902-08-retention-rule-form.png) | two-year retention rule on the bucket |
| 12-22 19:02 | 8 | [bucket-form](screenshots/1222-1902-08-bucket-form.png) | bucket settings |
| 12-22 19:07 | 8 | [admin-delete-blocked](screenshots/1222-1907-08-admin-delete-blocked.png) | console delete stopped by the retention rule |
| 12-22 19:10 | 9 | [write-only-url](screenshots/1222-1910-09-write-only-url.png) | one active write-only request |
| 12-22 19:10 | 9 | [alert-spl-with-copy-check](screenshots/1222-1910-09-alert-spl-with-copy-check.png) | alert search with the off-host copy check |
