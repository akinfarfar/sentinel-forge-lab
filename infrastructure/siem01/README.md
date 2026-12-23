# SIEM01 configuration (SERVERS, 192.168.70.10)

Configuration that protects log transport into SIEM01. Built in the
[SIEM01 transport hardening runbook](../../docs/runbooks/SF-04-siem01-transport-hardening.md); decision in
[ADR-0011](../../docs/adr/ADR-0011-authenticated-log-transport.md). Files are copies of the live files as of 2026-12-09; the 5651 archive files are from 2026-12-22.

| File | On SIEM01 | Purpose |
|---|---|---|
| [rsyslog/10-sf-remote.conf](rsyslog/10-sf-remote.conf) | `/etc/rsyslog.d/10-sf-remote.conf` | Loads `imtcp`; template + ruleset `sf_remote` (one file per sender IP and program). The plaintext 5514 `input()` was removed on 2026-12-09 |
| [rsyslog/11-sf-remote-tls.conf](rsyslog/11-sf-remote-tls.conf) | `/etc/rsyslog.d/11-sf-remote-tls.conf` | TLS listener 6514, **gtls** driver, `x509/name`, only peer `gw01-syslog` |
| [rsyslog/09-sf-5651-archive.conf](rsyslog/09-sf-5651-archive.conf), [rsyslog/12-sf-5651-status.conf](rsyslog/12-sf-5651-status.conf) | `/etc/rsyslog.d/` | Daily CLIENTS access log and the signing status log (2026-12-22, [ADR-0017](../../docs/adr/ADR-0017-tamper-evident-access-log-archive.md)); `10-sf-remote.conf` now calls `sf_5651` first |
| [sf5651/](sf5651/) | `/usr/local/sbin/`, `/etc/systemd/system/` | Seal, copy and verify scripts, service and timer |
| [splunk/sf_inputs_5651/](splunk/sf_inputs_5651/) | `/opt/splunk/etc/apps/` | Monitors the status log |
| [splunk/sf_receiver/local/inputs.conf](splunk/sf_receiver/local/inputs.conf) | `/opt/splunk/etc/apps/sf_receiver/local/` | `[splunktcp-ssl:9997]`, client certificate required, CN `web01-uf` |
| [splunk/sf_receiver/local/server.conf](splunk/sf_receiver/local/server.conf) | same app | `sslRootCAPath` = Splunk bundle + lab CA |
| [pki/server.ext](pki/server.ext), [pki/client.ext](pki/client.ext) | `~/sf-pki/` | OpenSSL extension files for lab server / client certificates |
| [pki/web/webca.cnf](pki/web/webca.cnf), [pki/web/web.ext](pki/web/web.ext) | `~/sf-pki/web/` | Name-constrained `SF Lab Web CA` and the Splunk Web server certificate |
| `system/local/web.conf` `[settings]` (excerpt in runbook step 8) | `/opt/splunk/etc/system/local/web.conf` | `serverCert` / `privKeyPath` → `/opt/splunk/etc/auth/sf-web/` (file not copied: Splunk writes many `expose:` stanzas into it) |

## Host firewall (ufw), live 2026-12-09

Default: deny incoming, allow outgoing, logging low.

```text
[ 1] 22/tcp     ALLOW IN  192.168.90.0/24   # SSH from mgmt
[ 2] 8000/tcp   ALLOW IN  192.168.90.0/24   # Splunk Web from mgmt
[ 3] 9997/tcp   ALLOW IN  192.168.60.10     # UF WEB01
[ 4] 6514/tcp   ALLOW IN  192.168.70.254    # syslog TLS GW01
```

## Accepted exposure

Splunk 10's PostgreSQL sidecar listens on `0.0.0.0:5432` (address hard-coded by the launcher; disabling it breaks the
KV store). Controls: ufw default deny (no 5432 rule) and `pg_hba.conf` `host all all all reject` (only loopback
`hostssl` allowed). See runbook step 9.

## Not in Git (never commit)

- CA private keys `sf-lab-ca.key` and `web/sf-web-ca.key`: **not on SIEM01 since 2026-12-11** — offline on a
  BitLocker USB drive (passphrases in the owner's password manager); signing procedure in runbook step 10.
- Service private keys (only in the service directories below; the duplicates in `~/sf-pki` were shredded
  2026-12-11): `siem01-s2s.key`, `siem01-syslog.key`, `siem01-web.key`,
  and the combined `siem01-s2s.pem` (certificate + key).
- `/etc/sf5651/bucket.url`: write-only bucket URL, mode 600 root.
- `/etc/rsyslog.d/tls/` and `/opt/splunk/etc/auth/sf/` hold keys: mode 640 `root:syslog` and 600 `splunk`.
- `/var/log/ufw.log` lines contain full MAC addresses; mask them (last octet only) in evidence.

## Certificates (public data)

| Certificate | Subject / SAN | EKU | Valid until | Key generated on |
|---|---|---|---|---|
| SF Lab Root CA | `O=Sentinel Forge Lab, CN=SF Lab Root CA`; SHA256 `E3:65:FE:3A:31:08:61:AE:A4:FA:B0:60:06:84:6E:F7:BB:06:67:7A:4C:81:54:2E:2F:6A:3E:1D:76:6F:8C:09` | CA | 2036-12-06 | SIEM01 |
| siem01-s2s | CN `siem01`; SAN `DNS:siem01, IP:192.168.70.10` | serverAuth | 2028-12-08 | SIEM01 |
| siem01-syslog | CN `siem01-syslog`; same SAN; serial `3AB7232D…35B628F2` | serverAuth | 2028-12-08 | SIEM01 |
| web01-uf | CN `web01-uf` | clientAuth | 2028-12-08 | WEB01 (CSR) |
| gw01-syslog | CN `gw01-syslog` (OPNsense added `C=NL`) | clientAuth | 2028-12-08 | GW01 (CSR) |
| SF Lab Web CA | `O=Sentinel Forge Lab, CN=SF Lab Web CA`; SHA256 `34:5D:6A:74:9D:29:EC:16:E6:CF:39:E1:93:D9:41:B3:B7:41:D7:43:26:7A:60:F7:82:E3:74:33:3E:DC:E9:BD`; SHA1 `DA39A8A2…239EFD8F`; name constraints, `pathlen:0`; trusted by Windows (CurrentUser) | CA | 2031-12-10 | SIEM01 |
| siem01-web | CN `siem01`; SAN `DNS:siem01, DNS:siem01.sf.home.arpa, IP:192.168.70.10`; SHA256 `08:8F:E1:DD…05:13:DF:17` | serverAuth | 2028-01-12 | SIEM01 |
