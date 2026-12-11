# WEB01 configuration (DMZ, 192.168.60.10)

Files that live in `/opt/sf-web/` on WEB01. Built in [SF-04 runbook](../../docs/runbooks/SF-04-web-dmz-lab.md) step 6, tuned in steps 8–9.

| File | On WEB01 | Purpose |
|---|---|---|
| [compose.override.yaml](compose.override.yaml) | `/opt/sf-web/compose.override.yaml` | WAF engines `On`; mounts the waf-juice tuning file |
| [waf-juice/REQUEST-900-EXCLUSION-RULES-BEFORE-CRS.conf](waf-juice/REQUEST-900-EXCLUSION-RULES-BEFORE-CRS.conf) | `/opt/sf-web/waf-juice/…` | CRS exclusions: 920350 off, 920420 off only on `/socket.io/` |
| [splunkforwarder/sf_web_uf/local/outputs.conf](splunkforwarder/sf_web_uf/local/outputs.conf) | `/opt/splunkforwarder/etc/apps/sf_web_uf/local/` | UF → SIEM01:9997 over TLS with client cert, server CN check (2026-12-09, ADR-0011) |
| [splunkforwarder/sf_web_uf/local/server.conf](splunkforwarder/sf_web_uf/local/server.conf) | same app | `sslRootCAPath` = Splunk bundle + lab CA |

Not in Git: `.env` (database root password, mode 600); `~/sf-pki/web01-uf.key` and `/opt/splunkforwarder/etc/auth/sf/web01-uf.pem` (private key). PENDING: add a sanitized `compose.yaml`
(copy from WEB01; the DVWA database password must be replaced by a placeholder) so the whole stack is reproducible.
