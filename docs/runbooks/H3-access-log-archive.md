# H3: Access log archive (5651 demo)

Built 2026-12-22, first real day sealed and restored 2026-12-23. Decision: [ADR-0017](../adr/ADR-0017-tamper-evident-access-log-archive.md).
Evidence: [evidence/H3](../../evidence/H3/README.md). Times are UTC.

```mermaid
flowchart LR
  WS01["WS01 (CLIENTS)"] --> GW01["GW01: DHCP lease + logged pass rule"]
  GW01 -- "syslog TLS 6514" --> RAW["SIEM01: raw/DAY.log"]
  RAW --> MAN["manifest: SHA-256 + previous manifest"]
  MAN -- "hash only" --> TSA["RFC 3161 timestamp"]
  MAN --> BUCKET["OCI bucket, 2-year retention"]
  MAN -- "status.log" --> ALERT["Splunk SF-5651-001"]
```

## 1. GW01: logged egress and DHCP on CLIENTS — VERIFIED

1. Download the configuration backup (System → Configuration → Backups).
2. Firewall rule in group `LAB_SEG`, above "Internet egress": pass, source CLIENTS net, destination any, **log on**, description
   `CLIENTS internet egress (5651 log)`. A rule on the CLIENTS interface would never match, because group rules run first.
3. Dnsmasq: add CLIENTS to the interfaces; range 192.168.80.100–150, lease 3600 s; host `ws01` → 192.168.80.10.
4. WS01: `netsh interface ipv4 set address name="Ethernet0" source=dhcp` and the same for `dnsservers`.

**Verify:** WS01 has .10, `Test-NetConnection 192.168.70.10 -Port 9997` is True, and this search shows a MAC beside each connection:

```text
index=network ((source="*dnsmasq-dhcp.log" "DHCPACK") OR (sourcetype=opnsense:filterlog action=pass interface=vmx4))
| rex "DHCPACK\(vmx4\) (?<ack_ip>\S+) (?<ack_mac>\S+)"
| eval ip=coalesce(ack_ip, src_ip)
| sort 0 _time
| streamstats last(ack_mac) AS mac by ip
| search dest_ip=* dest_ip!=192.168.70.10
| table _time mac ip src_port dest_ip dest_port
```

**Rollback:** delete the rule, range, host entry and interface; on WS01 set the static address 192.168.80.10/24, gateway and DNS .254.

## 2. SIEM01: archive, sealing, status — VERIFIED

From `infrastructure/siem01/`:

```bash
sudo install -d -o syslog -g adm -m 0750 /var/log/sf5651 /var/log/sf5651/raw
sudo install -d -o root -g adm -m 0750 /var/log/sf5651/signed
sudo install -d -m 0755 /etc/sf5651/tsa
sudo install -m 0755 sf5651/sf5651-*.sh /usr/local/sbin/
sudo install -m 0644 sf5651/sf5651-sign.service sf5651/sf5651-sign.timer /etc/systemd/system/
sudo install -m 0644 rsyslog/09-sf-5651-archive.conf rsyslog/10-sf-remote.conf rsyslog/12-sf-5651-status.conf /etc/rsyslog.d/
sudo cp -r splunk/sf_inputs_5651 /opt/splunk/etc/apps/ && sudo chown -R splunk:splunk /opt/splunk/etc/apps/sf_inputs_5651
sudo rsyslogd -N1
cd /etc/sf5651/tsa && sudo curl -fsS -O https://freetsa.org/files/cacert.pem -O https://freetsa.org/files/tsa.crt
sha256sum cacert.pem tsa.crt    # 2151b611…7e044438 and 8bfb0305…1ea13467, as published by FreeTSA
sudo systemctl daemon-reload && sudo systemctl restart rsyslog Splunkd
```

Enable the timer after step 3: the service also copies, and fails without the bucket URL.

## 3. OCI: bucket and write-only URL — VERIFIED

1. Bucket `sf-5651-archive`: Standard tier, private, **versioning off** (retention rules do not work with versioning).
2. Policies → Retention rules: `keep-2-years`, time-bound, 2 years, **lock off**.
3. Management → Pre-authenticated requests: `siem01-write`, target Bucket, *Permit object writes*, no listing. The form proposes
   one week; set one year. The URL is shown once: password manager, then SIEM01:

```bash
sudo install -m 0600 /dev/null /etc/sf5651/bucket.url
read -rs U      # paste, Enter
echo "$U" | sudo tee /etc/sf5651/bucket.url >/dev/null; unset U
sudo grep -c '^https://.*/o/' /etc/sf5651/bucket.url    # 1
sudo systemctl enable --now sf5651-sign.timer
```

**Rollback:** `sudo systemctl disable --now sf5651-sign.timer`, delete the pre-authenticated request, remove the three rsyslog
changes and restart rsyslog. The archive stays. The bucket can be deleted only after its retention rule and objects are gone.

## 4. Alert SF-5651-001 — VERIFIED

Paste [the SPL](../../detection/splunk/SF-5651-001-access-log-archive-not-sealed.spl); last 30 days, `*/5 * * * *`, results > 0, once,
throttle 2 h, High. It stays quiet for 20 minutes after splunkd starts.

## 5. Tamper test — VERIFIED

In a separate folder, so the real archive is never touched. Create `raw/` and `signed/` under `/root/t2`, three past days in `raw/`, then:

```bash
sudo SF5651_BASE=/root/t2 sf5651-sign.sh
sudo SF5651_BASE=/root/t2 sf5651-verify.sh
```

| Attempt | Result |
|---|---|
| `sed -i` on a sealed file | `Operation not permitted` |
| `chattr -i`, then edit one line | `BAD … log content changed` |
| Delete the newest day (raw, manifest, timestamp) | verify says `bad=0`; SF-5651-001 with the test base fired 18:50:03 |
| Upload the test days with `SF5651_PREFIX=test`, then overwrite one with the same URL | HTTP 403 `RetentionRuleViolation` |
| Read an object with the same URL | HTTP 404 |
| Delete an object in the console as administrator | blocked by the retention rule |

## 6. Restore test from the bucket only — VERIFIED

On another machine, with the day's three files from `archive/` and the two FreeTSA certificates:

```bash
gzip -dc 2026-12-22.log.gz | sha256sum
grep ^sha256= 2026-12-22.manifest
openssl ts -verify -data 2026-12-22.manifest -in 2026-12-22.tsr -CAfile cacert.pem -untrusted tsa.crt
```

Both hashes were `887af12f…a1704e` and the result was `Verification: OK`. OpenSSL also warns that `tsa.crt` is not a CA certificate, which is expected.

## Daily check

`sudo tail -n 5 /var/log/sf5651/status.log` shows `sealed`, `copied`, `verify_finished … bad=0` for yesterday. If the gateway is not up yet
when SIEM01 boots, the service retries every 10 minutes.

## Lessons

1. Dnsmasq did not match a reservation entered as `00-0C-29-…`. With colons it matched at the next renewal.
2. A hash chain cannot show that its last link is missing. Something outside it has to know what the last link was.
3. An alert with a boot guard cannot be tested in the first 20 minutes after a Splunk restart.
4. Splunk stores filterlog addresses as `src_ip` / `dest_ip`; a search on `src` returns nothing, without an error.
5. Read the default expiry of a pre-authenticated request: one week would have stopped the copies silently until the alert.
