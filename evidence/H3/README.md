# Evidence: H3 access log archive (5651 demo)

Command output and screenshots reviewed 2026-12-22 and 2026-12-23 (UTC). Runbook: [H3](../../docs/runbooks/H3-access-log-archive.md).
Six screenshots are saved here, indexed in [SCREENSHOTS.md](SCREENSHOTS.md); for the other items the reviewed session output is the source.

| # | What it proves | Step | Time | Status |
|---|---|---|---|---|
| 1 | Before: 7-day WAN pass log shows only 192.168.124.130 as source; WS01 logged to one destination | 1 | 12-22 15:58 | VERIFIED |
| 2 | Logged CLIENTS rule in place; 172 pass events with source 192.168.80.10 | 1 | 12-22 18:02 | VERIFIED |
| 3 | Reservation works after the MAC was entered with colons: WS01 .10, TCP 9997 True | 1 | 12-22 18:06 | VERIFIED |
| 4 | Correlation search: MAC beside internal IP, destination IP and port | 1 | 12-22 18:05 | VERIFIED |
| 5 | `rsyslogd -N1` clean, `raw/2026-12-22.log` filling, timer active, FreeTSA certificate hashes as published | 2 | 12-22 18:14 | VERIFIED |
| 6 | Tamper test: immutable refusal, edited day `BAD`, deleted newest day not seen by verify | 5 | 12-22 18:17 | VERIFIED |
| 7 | SF-5651-001 fired for the deleted newest day (test base), then back on the real base with 0 results | 4 | 12-22 18:50–18:51 | VERIFIED |
| 8 | Bucket upload; overwrite 403, read 404, console delete blocked | 3, 5 | 12-22 19:07 | VERIFIED |
| 9 | One active write-only request, expires 2027-12-12 19:00; alert SPL with the copy check saved | 3, 4 | 12-22 19:10 | VERIFIED |
| 10 | First real day: 2026-12-22, 311 lines, sealed, stamped 09:21:35, copied, verified, started by the timer after boot | 2 | 12-23 09:21 | VERIFIED |
| 11 | Restore on the host from bucket files only: same SHA-256, `Verification: OK` | 6 | 12-23 09:50 | VERIFIED |
| 12 | GW01 configuration backup taken after the change | 1 | 12-22 | Confirmed by the owner; file listing not reviewed |

Masking: last MAC octet only; no bucket URL, no tenancy namespace; SIEM01 `status.log` is safe to show.
