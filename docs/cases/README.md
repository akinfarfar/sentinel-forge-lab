# Investigation reports (lab)

Investigation write-ups from Sentinel Forge lab data. Each has a summary, scope, timeline, findings with the
evidence behind them, IOC and ATT&CK mapping, measured time to detect, recommendations, the questions I closed,
screenshots and the queries. I produced all of the activity in the lab on purpose (attack simulation or detection
validation); none of it is a real organisation's incident.

| Case | Date | Subject | Severity | Key finding |
|---|---|---|---|---|
| [SF-IR-001](SF-IR-001-web-dmz-attack.md) | 2026-12-08 | attack host to WEB01: SQLi, XSS, port scans | Medium | The largest wave (sqlmap) raised no alert, the WAF logged only for 75 min, no alert had an action. WEB01 daily blocked egress traced to Ubuntu call-home services |
| [SF-IR-002](SF-IR-002-ws01-detection-validation.md) | 2026-12-16, retest 2026-12-20 | WS01 Windows detections SF-WIN-001 to 004 | Low | A late event was missed (fixed, retested). Events from a host whose clock runs ahead never reached the index-time rules (proven, fixed, new rule SF-WIN-005) |

All times are UTC. Lab addresses are kept; nothing here identifies a person or a home network.
