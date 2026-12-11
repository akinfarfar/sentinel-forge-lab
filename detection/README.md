# Detections

Detection content for Sentinel Forge. Each rule is one file; the file starts with an SPL comment (```` ``` … ``` ````, Splunk 8.1+) holding the
metadata (ID, data source, ATT&CK technique, schedule). The live copy is a Splunk alert with the same ID in the
title (app *Search & Reporting*, owner admin, private).

| ID | Name | Data | ATT&CK | Logic | Test (VERIFIED) |
|---|---|---|---|---|---|
| [SF-WEB-001](splunk/SF-WEB-001-sqli-per-source.spl) | SQLi attempts per source | `index=web` ModSecurity audit | T1190 | ≥ 5 events with a CRS 942xxx rule per `src_ip` in 5 min | Fired 2026-12-08 14:45 UTC (KALI01 → DVWA, 403) |
| [SF-NET-001](splunk/SF-NET-001-port-scan-from-lab.spl) | Port scan from lab segment | `index=network` OPNsense filterlog | T1046 | ≥ 20 distinct blocked destination ports per `src_ip`/`dest_ip` in 5 min | Fired 2026-12-08 16:25 UTC (nmap 1–1000 → WEB01) |
| [SF-WEB-002](splunk/SF-WEB-002-xss-per-source.spl) | XSS attempts per source | `index=web` ModSecurity audit | T1190 | ≥ 5 events with a CRS 941xxx rule per `src_ip` in 5 min | Fired 2026-12-08 17:20 UTC (KALI01 → Juice Shop, 403) |

Common alert settings: Scheduled, cron `*/5 * * * *`, time range `-6m@m` → `-1m@m` (one minute for indexing delay),
trigger *Number of results > 0*, **For each result**, throttle by `src_ip` 30 minutes, action *Add to Triggered Alerts*,
severity High. No inline `earliest`/`latest` in the SPL.

## Known limits

- SF-WEB-001/002 count WAF rule hits, so they depend on CRS coverage at paranoia level 1 and fire on blocked
  (403) and allowed requests alike — the `status` column tells which.
- SF-NET-001 only sees ports that GW01 blocks **and logs**; a slow scan (below 20 ports per 5 minutes) is missed.
  A wider window (e.g. 24 h with a higher threshold) would be a second rule.
- SF-NET-001 is scoped to the ATTACK segment (`192.168.50.*`); widen when other segments need it.
- Source IPs are lab addresses; in Phase B (public edge) the same logic needs allow-lists and higher thresholds.

## Drift between Git and the live alerts (2026-12-08)

- Live SF-NET-001 uses Turkish field names from the build session (`port_sayisi`, `ilk`, `son`, `sure_sn`); Git uses
  English names. Logic is identical. PENDING: paste the Git version into the live alert.
- Live SF-WEB-002 is titled only `SF-WEB-002`. PENDING: rename to `SF-WEB-002 XSS attempts per source`.
