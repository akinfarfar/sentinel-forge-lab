# WAZUH01 — live configuration copies

Wazuh 4.14.11 **manager only** (no indexer, no dashboard, no Filebeat) on Ubuntu 24.04.5, 192.168.70.20 (SERVERS).
Decision: [ADR-0012](../../docs/adr/ADR-0012-wazuh-manager-only-to-splunk.md). Build: [SF-03 WAZUH01 runbook](../../docs/runbooks/SF-03-wazuh01-manager.md).

| File | Live path on WAZUH01 | Purpose |
|---|---|---|
| `splunkforwarder/sf_wazuh_uf/local/outputs.conf` | `/opt/splunkforwarder/etc/apps/sf_wazuh_uf/local/` | UF → SIEM01:9997, mTLS client cert CN `wazuh01-uf`, verifies server CN `siem01`, `useACK` |
| `splunkforwarder/sf_wazuh_uf/local/server.conf` | same | CA bundle used to verify SIEM01 |
| `splunkforwarder/sf_wazuh_uf/local/inputs.conf` | same | `alerts.json` → index `wazuh`, sourcetype `wazuh:alerts` |
| `systemd/10-sf-timeout.conf` | `/etc/systemd/system/wazuh-manager.service.d/` | start timeout 300 s (boot-time start exceeded the default) |
| `ossec/rules/local_rules.sf.xml` | appended to `/var/ossec/etc/rules/local_rules.xml` | rule 100100: silence rootcheck link-count false positive on FAT `/boot/efi` |

SIEM01 side: [`../siem01/splunk/sf_wazuh_props/`](../siem01/splunk/sf_wazuh_props/) (JSON line breaking and
timestamp, exported to `system`) and the `sslCommonNameToCheck` list in
[`../siem01/splunk/sf_receiver/local/inputs.conf`](../siem01/splunk/sf_receiver/local/inputs.conf).

Not in Git, by design: `/opt/splunkforwarder/etc/auth/sf/*` (private key, certificate, CA bundle; dir 700,
files 600 `splunkfwd`), `/var/ossec/etc/authd.pass` (enrollment password, 640 `root:wazuh`), UF admin
`user-seed` password, `/var/ossec/etc/client.keys`. All secrets live in the password manager.

Settings changed from package defaults on the manager (`/var/ossec/etc/ossec.conf`, backup `~/ossec.conf.bak`):

```xml
<auth>
  ...
  <use_password>yes</use_password>
</auth>
```

Host firewall (ufw, default deny in):

| # | Port | From | Comment |
|---|---|---|---|
| 1 | 22/tcp | 192.168.90.0/24 | SSH from mgmt |
| 2 | 1514,1515/tcp | 192.168.70.10 | Wazuh agent SIEM01 |
| 3 | 1514,1515/tcp | 192.168.60.10 | Wazuh agent WEB01 |
| 4 | 1514,1515/tcp | 192.168.70.254 | Wazuh agent GW01 |
| 5 | 1514,1515/tcp | 10.200.0.2 | Wazuh agent sf-edge01 (WireGuard, [ADR-0014](../../docs/adr/ADR-0014-wireguard-gw01-edge-tunnel.md)) |

API 55000 listens on `0.0.0.0` (package default) but has **no** ufw rule → unreachable from other hosts.
