# ADR-0011: Mutually authenticated TLS for all log transport into SIEM01

- **Status:** Accepted
- **Date:** 2026-12-09
- **Deciders:** project owner
- **Related:** [ADR-0007](ADR-0007-splunk-centric-siem.md) (Splunk-centric SIEM), [ADR-0009](ADR-0009-web-attack-defense-layer.md),
  [ADR-0010](ADR-0010-dmz-attack-firewall-policy.md); runbook [SF-04 SIEM01 transport hardening](../runbooks/SF-04-siem01-transport-hardening.md)

## Context

Until 2026-12-08 two log streams reached SIEM01 in plaintext and without sender authentication:

- WEB01 Splunk Universal Forwarder → TCP 9997 (Splunk-to-Splunk).
- GW01 (OPNsense, syslog-ng) → rsyslog TCP 5514 → files → Splunk index `network`.

WEB01 sits in the DMZ next to deliberately vulnerable apps. GW01's firewall log is the evidence for SF-NET-001.
Anyone on a path to SIEM01 could read the logs, or **inject fake events** (poison detections, hide an attack).
SIEM01 also had no host firewall, so the GW01 firewall rules were the only filter.

## Alternatives considered

1. **Plaintext + host firewall only.** Source-IP filtering stops other segments, but not a spoofed or compromised
   host on the allowed path, and gives no confidentiality.
2. **TLS with Splunk's default certificates.** Every Splunk install ships the same `SplunkCommonCA` key, so it
   proves nothing about the peer.
3. **Public CA.** Cannot issue for private IPs / internal names; adds an external dependency.
4. **Private lab CA, mutual TLS, plus host firewall (chosen).**
5. **RELP over TLS for syslog.** Adds librelp (several 2026 advisories) and is not offered by OPNsense's GUI;
   plain RFC 5425-style TLS syslog is.

## Decision

Option 4.

- **Lab CA** `SF Lab Root CA` (10 years, key passphrase-protected, on SIEM01 under `~/sf-pki`, mode 700).
  Each service has **its own key**. Client keys are generated **on the client** (CSR flow); only the CSR and the
  signed certificate move.
- **Splunk 9997:** `[splunktcp-ssl:9997]` with `requireClientCert = true` and `sslCommonNameToCheck = web01-uf`;
  the UF verifies the server (`sslVerifyServerCert = true`, CN `siem01`). TLS 1.2 / 1.3 only.
- **Syslog:** GW01 sends TLS(4) to `192.168.70.10:6514` with client certificate `gw01-syslog`; GW01 verifies the
  server name against SAN `IP:192.168.70.10`. rsyslog `imtcp` on 6514 uses the **gtls** stream driver,
  `authMode = x509/name`, `permittedPeer = gw01-syslog`. Plaintext 5514 is removed.
- **Host firewall (ufw)** on SIEM01: default deny inbound; only 22 / 8000 from the management net, 9997 from WEB01,
  6514 from GW01. It stays as an independent layer even with TLS.

### Why gtls and not ossl (tested, not assumed)

With the **ossl** driver (rsyslog 8.2312.0-3ubuntu9.6, Ubuntu 24.04) a client certificate signed by the lab CA with
the **wrong CN** (`sf-test-wrong`) was **accepted** and its message written; a connection without a certificate was
rejected. So chain validation worked but `permittedPeer` was not enforced. Reading the 8.2312 source
(`runtime/nsd_ossl.c`): when the server-side handshake does not finish on the first call, the connection is marked
for retry, and the later completion inside `SSL_read` never runs the peer-name check (`osslChkPeerAuth`). Current
upstream code retries the handshake through the check; the 8.2312 **gtls** driver checks after a deferred handshake.
After switching to gtls, the same test was **rejected** ("peer name not authorized … CN: sf-test-wrong") and the
positive control (`gw01-syslog`) accepted. `rsyslog-openssl` was removed so the driver cannot be selected by mistake.
The root cause is our reading of the source; the behaviour difference is proven by test.

## Consequences

- **Lesson:** "TLS works" and "authentication works" are separate claims. Only a test with a valid-but-wrong
  identity, plus a positive control, proves the second.
- All lab leaf certificates expire **2028-12-08**; renew before then (reminder 2028-11-08). CA expires 2036-12-06.
- **No CRL.** Revocation means re-issuing the CA. Two web01 client certificates (serials ending `…28EF`, `…28F0`)
  were issued by mistake with keys created on SIEM01; the keys were shredded, the certificates remain valid until 2028. Decision 2026-12-11: no CRL (see addendum).
  Short-lived (1 day) test certificates were used for negative tests and their keys shredded.
- ~~The CA key lives on SIEM01~~ — since 2026-12-11 both CA keys are offline (see addendum below).
- rsyslog restarts make GW01 reconnect after about 60–90 s; GW01 queues meanwhile (Splunk shows a 60 s lag spike,
  no empty minute). During the 9997 cut-over and its wrong-CN test, forwarder lag peaked at 350 s, then drained
  (useACK, no empty minute).
- Adding a log source now needs a CSR, a signed certificate, a `permittedPeer` / CN entry and a ufw rule.

## Addendum 2026-12-11: Splunk Web certificate

Splunk Web (8000) now uses a certificate from a **second, separate CA**, `SF Lab Web CA`, with critical name
constraints (lab names and the five lab subnets only) and `pathlen:0`. Only this CA is trusted by Windows
(`CurrentUser\Root` of the admin user). Reason: a root in the browser store is valid for every website, and the CA keys
live on SIEM01. `SF Lab Root CA` (log transport) is not trusted by any browser. Details:
[runbook step 8](../runbooks/SF-04-siem01-transport-hardening.md).

## Addendum 2026-12-11: CA keys offline

Both CA private keys were moved from SIEM01 to one BitLocker To Go USB drive (password and recovery key in the owner's
password manager). A restore drill proved both passphrases and that each key matches its CA certificate; then the
originals were shredded. A SIEM01 compromise can no longer mint certificates. Accepted risks: a single copy (loss
means re-issuing a CA, services keep running), and `shred` on a virtual SSD-backed disk is not a guaranteed erase
(remnants stay passphrase-encrypted). Signing now needs the drive: [runbook step 10](../runbooks/SF-04-siem01-transport-hardening.md).

## Addendum 2026-12-11: no CRL, revocation by key destruction

A CRL was considered for the two mistaken `web01-uf` certificates and **rejected**:

- They carry CN `web01-uf`, so only the Splunk 9997 receiver would accept them. Splunk checks CRLs (PEM files in
  `$SPLUNK_HOME/etc/auth/crl`) only when installed in FIPS / Common Criteria mode, which needs a reinstall; in our
  install a CRL would block nothing.
- rsyslog (`streamDriver.CRLFile`) could enforce a CRL on 6514, but that listener already accepts only
  `gw01-syslog`, so the CRL would add no protection there.
- A CRL also needs the offline CA key for every refresh (`nextUpdate`), i.e. recurring work for no effect.

Accepted control: a certificate is useless without its private key, and both keys were shredded on SIEM01 the day
they were made (no VM snapshot of SIEM01 exists from that day). Residual risk: `shred` on a virtual SSD-backed disk
is not a guaranteed erase. Plan: **rotate the CA** (new root, re-issue all leaf certificates) at the 2028 renewal, or
immediately if a lab private key is suspected compromised.

## Evidence

[evidence/SF-04](../../evidence/SF-04/README.md) items 27–41 (2026-12-09), 42–45 and 49–52 (2026-12-11).

## Revisit trigger

- A new log source (WAZUH01, Windows UF, OCI edge over WireGuard), or
- Ubuntu ships an rsyslog with the ossl fix and a reason to prefer OpenSSL appears, or
- a certificate nears expiry or a key is suspected compromised.
