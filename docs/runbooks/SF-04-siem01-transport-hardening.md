# SF-04 Runbook: SIEM01 transport hardening (host firewall, 9997 mTLS, syslog over TLS)

_Steps 1–7 performed and **VERIFIED 2026-12-09 (UTC)**, steps 8–10 **2026-12-11 (UTC)**._ Follow-up to the [SF-04 runbook](SF-04-web-dmz-lab.md)
steps 1–3 (which built the plaintext pipeline). Decision: [ADR-0011](../adr/ADR-0011-authenticated-log-transport.md).
Live config copies: [infrastructure/siem01/](../../infrastructure/siem01/README.md),
[infrastructure/web01/](../../infrastructure/web01/README.md). Evidence: [evidence/SF-04](../../evidence/SF-04/README.md) items 27–41.

Each step: **goal → principle → command → expected → verification → rollback** (+ problems met / lessons).

## Result at a glance

| Item | Before | After | State |
|---|---|---|---|
| SIEM01 host firewall | none (all ports reachable from routed segments) | ufw default deny in; 22/8000 from 192.168.90.0/24, 9997 from .60.10, 6514 from .70.254 | VERIFIED |
| WEB01 UF → SIEM01 | TCP 9997 plaintext | 9997 TLS 1.2/1.3, client cert CN `web01-uf` required, UF verifies CN `siem01` | VERIFIED |
| GW01 → SIEM01 syslog | TCP 5514 plaintext | TLS 6514, client cert CN `gw01-syslog` required (rsyslog gtls), GW01 verifies SAN IP | VERIFIED |
| Plaintext listeners | 9997, 5514 | none | VERIFIED |
| CA private keys | on SIEM01 (`~/sf-pki`) | offline on a BitLocker USB drive; restore drill passed; originals shredded | VERIFIED |
| Splunk Web 8000 | Splunk default cert (`SplunkCommonCA`), browser warning, TOFU | cert from name-constrained `SF Lab Web CA`, trusted by the admin's Windows user, no warning | VERIFIED |

## Conventions used in every command block

- **Host guard:** every block starts with `if [ "$(hostname)" = siem01 ]; then … else echo "YANLIS MAKINE: $(hostname)"; fi`
  (or `web01`). Two blocks meant for WEB01 were once run on SIEM01 and created keys on the wrong host.
- **Globs under `sudo`:** in a mode-700 directory the shell expands `*.pem` *before* `sudo` and fails; use
  `sudo sh -c '…'`.
- **Passphrase prompts:** run commands that use the CA key on their own line, not inside long pasted blocks.
- **Long waits:** blocks with `sleep 90` must not be interrupted (Ctrl-C).

## Step 1: SIEM01 host firewall (ufw)

- **Goal:** only the hosts that need a SIEM01 port can reach it.
- **Principle:** GW01 filters between segments, but SIEM01 should not rely on one control. Source-IP rules on the
  host also stop syslog spoofing from other segments. Allow the SSH rule **before** `ufw enable`.
- **Commands:**

  ```bash
  sudo ufw default deny incoming && sudo ufw default allow outgoing && sudo ufw logging low
  sudo ufw allow proto tcp from 192.168.90.0/24 to any port 22   comment 'SSH from mgmt'
  sudo ufw allow proto tcp from 192.168.90.0/24 to any port 8000 comment 'Splunk Web from mgmt'
  sudo ufw allow proto tcp from 192.168.60.10   to any port 9997 comment 'UF WEB01'
  sudo ufw allow proto tcp from 192.168.70.254  to any port 5514 comment 'syslog GW01'   # removed in step 6
  sudo ufw enable        # answer y to the "may disrupt existing ssh connections" prompt
  sudo ufw status numbered verbose
  ```

- **Verification:** from the host (192.168.90.1), `Test-NetConnection 192.168.70.10 -Port 5514 / 8089 / 5432` →
  `True` before, `False` after; `[UFW BLOCK]` lines in `/var/log/ufw.log`; WEB01 UF still `ESTAB` on 9997;
  GW01 `filterlog.log` still updated; a **new** SSH session and a Splunk Web reload both work.
- **Finding:** Splunk 10 starts a bundled PostgreSQL (`/opt/splunk/bin/postgres`) listening on **0.0.0.0:5432**.
  Now blocked by ufw; see step 9 (cannot be bound to localhost or disabled; accepted with two controls).
- **Rollback:** `sudo ufw disable`.
- **Problems met:** answering `n` to the SSH warning aborts `ufw enable` (nothing changes); rerun and answer `y`.

## Step 2: Lab CA and certificates

- **Goal:** a private CA that signs one certificate per service; private keys stay on the host that uses them.
- **Principle:** with Splunk's default certificates every Splunk install shares one CA key, so they authenticate
  nothing. A client proves its identity only if *its own* key never leaves it, so clients send a **CSR**.
- **CA (SIEM01, `~/sf-pki`, mode 700):**

  ```bash
  openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:4096 -aes256 -out sf-lab-ca.key
  openssl pkey -in sf-lab-ca.key -noout && echo CA-KEY-OK          # positive control for the passphrase
  openssl req -x509 -new -key sf-lab-ca.key -sha256 -days 3650 \
    -subj "/O=Sentinel Forge Lab/CN=SF Lab Root CA" -out sf-lab-ca.pem
  openssl x509 -in sf-lab-ca.pem -noout -fingerprint -sha256
  ```

  _Pattern: subject, validity and fingerprint are verified; the exact CA key algorithm / size was not captured in
  evidence (check with `openssl x509 -in sf-lab-ca.pem -noout -text`)._
  Expected fingerprint: `E3:65:FE:3A:…:6F:8C:09` (full value in [infrastructure/siem01](../../infrastructure/siem01/README.md)).
  Extension files: [server.ext](../../infrastructure/siem01/pki/server.ext) (serverAuth, SAN `DNS:siem01, IP:192.168.70.10`),
  [client.ext](../../infrastructure/siem01/pki/client.ext) (clientAuth).
- **Server certificate:** key + CSR on SIEM01, sign with `server.ext`, 730 days.
- **Client certificate (pattern):** key + CSR **on the client**, copy only the CSR to SIEM01, then

  ```bash
  openssl x509 -req -in <name>.csr -CA sf-lab-ca.pem -CAkey sf-lab-ca.key -CAserial sf-lab-ca.srl \
    -days 730 -sha256 -extfile client.ext -out <name>.crt
  openssl verify -CAfile sf-lab-ca.pem <name>.crt
  ```

- **Verification:** `verify … OK`; SAN / EKU as expected; certificate and key belong together:
  `openssl x509 -in X.crt -noout -pubkey | sha256sum` = `openssl pkey -in X.key -pubout | sha256sum`.
- **Problems met:**
  - The first CA key's passphrase did not work afterwards (paste / keyboard layout); the CA was recreated and the
    `CA-KEY-OK` positive control added right after creation.
  - Two `web01-uf` certificates (serials ending `…28EF`, `…28F0`) were issued from keys created on SIEM01 by
    running WEB01 blocks on the wrong host. The keys were shredded; there is no CRL, so the certificates stay
    valid until 2028 (risk accepted in ADR-0011). Host guards were introduced after this.
- **Rollback:** delete the files in `~/sf-pki` (nothing uses them until step 3).

## Step 3: Splunk 9997 with mutual TLS

- **Goal:** only WEB01's forwarder may send to 9997, encrypted, and it only sends to the real SIEM01.
- **SIEM01:** `/opt/splunk/etc/auth/sf/` (700 `splunk`): `siem01-s2s.pem` = certificate + key + CA (600),
  `ca-bundle.pem` = Splunk `cacert.pem` + lab CA (600). App `sf_receiver/local/`:
  [inputs.conf](../../infrastructure/siem01/splunk/sf_receiver/local/inputs.conf) (`[splunktcp-ssl:9997]`,
  `requireClientCert = true`, `sslCommonNameToCheck = web01-uf`, TLS 1.2/1.3) and
  [server.conf](../../infrastructure/siem01/splunk/sf_receiver/local/server.conf) (`sslRootCAPath`). Backup of the
  old app: `~/sf_receiver.bak`.
- **WEB01:** key generated on WEB01 (`~/sf-pki/web01-uf.key`, 600); `/opt/splunkforwarder/etc/auth/sf/web01-uf.pem`
  and `ca-bundle.pem` (600 `splunkfwd`). App `sf_web_uf/local/`:
  [outputs.conf](../../infrastructure/web01/splunkforwarder/sf_web_uf/local/outputs.conf) (`clientCert`,
  `sslVerifyServerCert = true`, `sslCommonNameToCheck = siem01`) and
  [server.conf](../../infrastructure/web01/splunkforwarder/sf_web_uf/local/server.conf). Backup: `~/sf_web_uf.bak`.
- **Verification:** UF `ESTAB` to 9997 after both restarts; `index=_internal host=web01` keeps arriving.
- **Negative tests:**
  - plaintext client → `wrong version number` (server speaks only TLS);
  - TLS client without certificate → `tlsv13 alert certificate required` (alert 116);
  - UF with a wrong expected server CN → 0 connections and an X509 CN mismatch error; restored → 1 connection.
- **Data loss check:** `index=_internal host=web01 | eval lag=_indextime-_time | timechart span=1m count max(lag)`
  → no empty minute; lag peaked at 350 s (10:52) during the tests, then back to about 3 s (useACK resends).
- **Problems met:**
  - `sudo chown splunk: /opt/splunk/etc/auth/sf/*.pem` failed (glob expanded by the unprivileged shell) → `sudo sh -c`.
  - The UF logs a WARN "`[tcpout]/sslVerifyServerCert is false`". It refers to the global stanza; the group-level
    setting is active, as the wrong-CN test proved. Do not trust a warning or a setting without a negative test.
  - The first lag screenshot showed only page 1 of the timechart; always check the last page (the newest minutes).
- **Rollback:** restore `~/sf_receiver.bak` and `~/sf_web_uf.bak`, restart Splunk and the UF.

## Step 4: GW01 client certificate and lab CA on OPNsense

- **Goal:** GW01 has its own key and trusts only certificates signed by the lab CA.
- **Before:** GW01 configuration backup downloaded (`config-gw01…-20261209111423.xml`, 90 KB) — also the PENDING
  "backup after DMZ/ATTACK rules".
- **GW01 GUI:**
  1. *System → Trust → Authorities → +*: **Import an existing Certificate Authority**, `SF Lab Root CA`, paste the
     CA certificate, **leave the private key empty**. Check the SHA256 fingerprint in the (i) dialog = `E3:65:…:8C:09`.
  2. *System → Trust → Certificates → +*: **Create a Certificate Signing Request**, CN `gw01-syslog`, RSA, SHA256.
     Copy the **CSR** (not the private key) to SIEM01, sign with `client.ext`, paste the signed certificate back
     into the same entry (*Certificate data*). The row shows Issuer `SF Lab Root CA`, purpose `id-kp-clientAuth`.
- **Problems met:**
  - `Invalid X509 certificate … ossl_store … unsupported`: extra text in the paste (heading line, second
    certificate). Print each certificate alone with `openssl x509 -in X -outform PEM` and paste exactly one
    `BEGIN … END` block.
  - `error 20 … unable to get local issuer certificate`: the client certificate was pasted before the CA existed in
    *Authorities*. Import the CA first.
  - OPNsense filled `C=NL` from form defaults; harmless.
- **Rollback:** delete both Trust entries (nothing uses them until step 5).

## Step 5: rsyslog TLS listener on 6514 and GW01 cut-over

- **Goal:** a second, TLS-only listener next to 5514, then move GW01 to it without losing logs.
- **Principle:** parallel listener first, switch, verify, and only then remove the old path (cheap rollback).
  The same ruleset `sf_remote` keeps file paths, so nothing changes on the Splunk side.
- **SIEM01:**

  ```bash
  sudo apt-get install -y rsyslog-gnutls          # first attempt used rsyslog-openssl, see step 6
  sudo install -d -o root -g syslog -m 750 /etc/rsyslog.d/tls
  sudo install -o root -g syslog -m 640 ~/sf-pki/siem01-syslog.key ~/sf-pki/siem01-syslog.crt ~/sf-pki/sf-lab-ca.pem /etc/rsyslog.d/tls/
  # /etc/rsyslog.d/11-sf-remote-tls.conf -> infrastructure/siem01/rsyslog/11-sf-remote-tls.conf
  sudo rsyslogd -N1 -f /etc/rsyslog.conf && sudo systemctl restart rsyslog
  sudo ufw allow proto tcp from 192.168.70.254 to any port 6514 comment 'syslog TLS GW01'
  ```

  `siem01-syslog` is a separate server certificate (CN `siem01-syslog`, same SAN as siem01-s2s) so rsyslog never
  reads Splunk's key. rsyslog drops to `syslog:syslog`, hence `640 root:syslog`. AppArmor (`rsyslogd` in enforce
  mode) allows `/etc/rsyslog.d/** r`, so the keys live there.
- **Listener check:** `ss` shows 6514 LISTEN; no `apparmor … denied` in the kernel log;
  `openssl s_client -connect 127.0.0.1:6514 -CAfile sf-lab-ca.pem -verify_ip 192.168.70.10` →
  `subject=CN = siem01-syslog`, `Verify return code: 0 (ok)`, then alert 116 (no client certificate).
- **GW01:** *System → Settings → Logging → Remote*, edit the existing destination (a second destination would
  duplicate every event): Transport **TLS(4)**, Hostname `192.168.70.10`, Port **6514**, Certificate
  **gw01-syslog client**, RFC 5424 on; Save + Apply. "Nothing selected" in Applications / Levels / Facilities = all.
- **Verification:** before: `ESTAB 192.168.70.10:5514 ← 192.168.70.254`; after: only `:6514 ← .70.254`;
  `filterlog.log` keeps growing; Splunk `index=network host=gw01*` per minute has no empty minute.
- **Rollback:** set the GW01 destination back to TCP(4) / 5514 / no certificate.

## Step 6: Negative tests (and the ossl finding)

- **Goal:** prove that wrong senders are **rejected**, not only that the right one works.
- **Tests (SIEM01 unless noted):**

  | Test | Expected | Result |
  |---|---|---|
  | Host 192.168.90.1 → 6514 | blocked by ufw | `TcpTestSucceeded False` |
  | Plaintext `logger --tcp -P 6514` | not written | not written |
  | No client certificate (`s_client`) | rejected | alert 116 |
  | Lab-CA certificate, CN `sf-test-wrong` | rejected | **accepted with ossl** → rejected with gtls |
  | Lab-CA certificate, CN `gw01-syslog` (positive control) | written | written |

  Test certificates were valid for 1 day, signed with `client.ext`; keys shredded right after the test
  (`shred -u tmp-test/*.key`).

  ```bash
  printf '<14>1 %s siem01 sftest - - - SF-TEST2-CN-%s\n' "$(date -u +%FT%TZ)" "$cn" \
    | timeout 5 openssl s_client -quiet -connect 127.0.0.1:6514 -cert $cn.crt -key $cn.key -CAfile ../sf-lab-ca.pem
  sudo grep -rh "SF-TEST2-CN-" /var/log/remote/127.0.0.1/
  ```

- **Finding:** with `streamDriver.name="ossl"` (rsyslog 8.2312.0-3ubuntu9.6) the wrong-CN certificate was accepted.
  Cause (from the 8.2312 source, `runtime/nsd_ossl.c`): a server handshake that does not finish in the first call is
  marked for retry, and its later completion in `SSL_read` skips `osslChkPeerAuth`. Fix applied: install
  `rsyslog-gnutls`, set `streamDriver.name="gtls"`, restart. Same test → journal
  `peer name not authorized - not permitted to talk to it. Names: CN: sf-test-wrong;` and the client sees
  `errno=104`; `gw01-syslog` still accepted; GW01 reconnected on its own.
- **Rollback:** `~/11-sf-remote-tls.conf.ossl.bak` (do not use; kept only as a record).

## Step 7: Remove plaintext 5514

- **Commands:**

  ```bash
  sudo cp /etc/rsyslog.d/10-sf-remote.conf ~/10-sf-remote.conf.bak
  sudo sed -i '/input(type="imtcp" port="5514"/d' /etc/rsyslog.d/10-sf-remote.conf
  sudo rsyslogd -N1 -f /etc/rsyslog.conf && sudo systemctl restart rsyslog
  sudo ufw delete allow proto tcp from 192.168.70.254 to any port 5514
  sudo apt-get remove -y rsyslog-openssl          # driver can no longer be chosen by mistake
  ```

- **Verification:** only 6514 LISTEN; GW01 `ESTAB` on 6514 after about 60–90 s; ufw has 4 rules;
  `lmnsd_gtls.so` and `lmnsd_ptcp.so` only; `logger --tcp -P 5514` → `failed to connect`.
  Splunk 12:24–12:54: no empty minute; 60 s lag spikes at each rsyslog restart (12:35, 12:37, 12:47, 12:52),
  back to ≤ 3 s within a minute (GW01 queues while disconnected).
- **Rollback:** restore `~/10-sf-remote.conf.bak`, re-add the ufw 5514 rule, set GW01 back to TCP(4)/5514.

## Step 8: Splunk Web certificate from a name-constrained Web CA (2026-12-11)

- **Goal:** the browser verifies Splunk Web without a warning and without trusting a CA that could impersonate
  any website.
- **Decision:** a **separate** `SF Lab Web CA` instead of `SF Lab Root CA`. A root added to Windows is valid for every
  site; its key lives on SIEM01. The Web CA carries **critical name constraints**, so even a stolen key can only issue
  certificates that clients accept for lab names / lab subnets. Windows trusts **only** the Web CA, in
  `CurrentUser\Root` (not LocalMachine). The S2S / syslog CA stays untrusted by Windows.
- **CA (SIEM01, `~/sf-pki/web`, mode 700):** [webca.cnf](../../infrastructure/siem01/pki/web/webca.cnf) —
  `CA:TRUE, pathlen:0`, permitted `DNS:siem01`, `DNS:sf.home.arpa`, `IP:192.168.50/60/70/80/90.0/24` (home LAN and
  everything else excluded). RSA 4096, AES-256 key (`WEBCA-KEY-OK` positive control), 5 years.

  ```bash
  openssl req -x509 -new -key sf-web-ca.key -sha256 -days 1825 -subj "/O=Sentinel Forge Lab/CN=SF Lab Web CA" \
    -config webca.cnf -extensions v3_webca -out sf-web-ca.pem
  ```

- **Server certificate:** RSA 3072 key **without** passphrase (Splunk Web expects a plain RSA key), CN `siem01`,
  [web.ext](../../infrastructure/siem01/pki/web/web.ext) SAN `DNS:siem01, DNS:siem01.sf.home.arpa, IP:192.168.70.10`,
  397 days.
- **Negative test (name constraints):** the Web CA signed a 1-day certificate for `example.com` / `1.1.1.1`;
  `openssl verify` → `error 47 … permitted subtree violation`. The CA *can* sign anything; the **verifier** enforces
  the constraint, and `critical` forces clients that do not understand it to reject the CA.
- **Splunk Web:** files in `/opt/splunk/etc/auth/sf-web/` (700 / 600 `splunk`); `system/local/web.conf`
  (backup `~/web.conf.bak`) — the existing `sslPassword` line (for Splunk's encrypted default key) removed:

  ```ini
  [settings]
  enableSplunkWebSSL = 1
  serverCert = /opt/splunk/etc/auth/sf-web/siem01-web.crt
  privKeyPath = /opt/splunk/etc/auth/sf-web/siem01-web.key
  ```

  `btool` then still shows `sslPassword = password` from `system/default`; unused for an unencrypted key.
  `systemctl restart Splunkd`.
- **Verification:** `openssl s_client -connect 127.0.0.1:8000 -CAfile sf-web-ca.pem -verify_ip 192.168.70.10` →
  issuer `SF Lab Web CA`, `Verify return code: 0`; SHA256 `08:8F:E1:DD:79:52:B9:14:4E:CA:74:E7:2E:0C:97:29:BE:AA:2E:D4:29:71:41:49:EB:06:BC:B3:05:13:DF:17`.
  WEB01 9997 and GW01 6514 reconnected after the restart.
- **Windows trust:** copy `sf-web-ca.pem` with `scp`; SHA1 thumbprint `DA39A8A21C85CE80A65F98D67B015A94239EFD8F`
  identical on SIEM01 (`openssl … -sha1`), in the file (`Get-PfxCertificate`) and in the store;
  `Import-Certificate … -CertStoreLocation Cert:\CurrentUser\Root`.
- **Browser:** Chromium-based browser, `https://192.168.70.10:8000` without warning; certificate viewer: issued to
  `siem01` by `SF Lab Web CA`, SHA-256 `088fe1dd…513df17` = server. Firefox keeps its own store (warning expected).
- **Rollback:** `sudo cp -p ~/web.conf.bak /opt/splunk/etc/system/local/web.conf && sudo systemctl restart Splunkd`;
  `Get-ChildItem Cert:\CurrentUser\Root | Where-Object Subject -like "*SF Lab Web CA*" | Remove-Item`.

## Step 9: Splunk's bundled PostgreSQL on 0.0.0.0:5432 (finding, accepted) (2026-12-11)

- **Goal:** the PostgreSQL sidecar that Splunk 10 starts should not listen on the network.
- **Read-only findings:**
  - `/opt/splunk/bin/postgres … -p 5432 -h 0.0.0.0 …` — the address is passed **on the command line** by Splunk's
    `splunk-postgres` launcher; a command-line option overrides `postgresql.conf`, so editing that file cannot help.
    No supported setting for the listen address was found (`server.conf` `[postgres]` / `[ipc_broker]` set only
    ports; Splunk's sidecar documentation lists none). The other sidecar ports (pgbouncer 6432, traefik 5433/5434,
    nanny 5435) already listen on 127.0.0.1 only.
  - `pg_hba.conf` (data dir `/opt/splunk/var/packages/data/postgres/db/`) accepts only `hostssl` from
    `127.0.0.1/32` / `::1/128` (scram-sha-256 or trust for the local pgbouncer auth user) and has
    `host all all all reject`: a remote client can open TCP and TLS but cannot authenticate.
  - The postgres command line contains a Splunk-encrypted (`$8$…`) passphrase command argument: never copy `ps`
    output of this process into evidence without removing it.
- **Test: disable the sidecar** (`[postgres] disabled = true` in a separate app `sf_hardening/local/server.conf`,
  documented Splunk setting). Ports and processes disappeared, 8000/8089/9997/6514 stayed up — but splunkd `ERROR`
  lines went from **2 per 10 min to 1,125 per 10 min**, including
  `KVServiceCollectionsConfRecoveryThread … /kvstore/v1beta1/ping … Connection refused`: in Splunk 10 the **KV store
  runs on this PostgreSQL**. **Rolled back** (`rm -r …/apps/sf_hardening`, restart): `kvstore-status` → `ready`,
  ERROR back to 1 per minute window, WEB01 9997 and GW01 6514 `ESTAB`.
- **Decision:** accept 0.0.0.0:5432 with two independent controls — ufw (default deny; 5432 not allowed from
  anywhere, host test `False`) and `pg_hba` (`host all all all reject`). Revisit on Splunk upgrades.
- **Lesson:** "Not used" must be proven through the health of **dependent** services (here the KV store and the
  error rate), not only by ports and processes. Set a rollback rule before the change ("new errors → roll back").

## Step 10: CA keys offline (2026-12-11)

- **Goal:** neither CA private key (`SF Lab Root CA`, `SF Lab Web CA`) is stored on SIEM01, the host the CAs protect.
- **Principle:** a CA key is only online while it signs. Before deleting the original, prove that the offline copy is
  complete, opens with the passphrase and belongs to the CA certificate (a backup is not a backup until restored).
- **Storage:** one USB drive with BitLocker To Go (whole drive, compatible mode), unlock password and recovery key in
  the owner's password manager, **not** on the drive. Layout `SF-CA\lab\` and `SF-CA\web\`, each with `.key`, `.srl`,
  `.pem`. A single copy is an accepted risk (loss → re-issue a CA and its certificates; running services keep working,
  they use certificates, not CA keys).
- **2a Reference hashes (SIEM01, before the copy):** `sha256sum` of both `.key` and `.srl` files saved; both keys start
  with `BEGIN ENCRYPTED PRIVATE KEY`.
- **2b Drive and copy (host, PowerShell as administrator):**

  ```powershell
  manage-bde -status F: | Select-String "Conversion Status|Percentage Encrypted|Protection Status|Lock Status"
  scp -i $k sfadmin@192.168.70.10:sf-pki/sf-lab-ca.key … "F:\SF-CA\lab\"      # and web\, all six files
  Get-ChildItem F:\SF-CA -Recurse -File | Get-FileHash -Algorithm SHA256
  ```

  Expected: `Fully Encrypted`, `100,0%`, `Protection On`; the four key/serial hashes equal the references.
- **3 Restore drill (SIEM01, temporary directory):** copy both keys from the drive to `~/ca-restore` (mode 700), then
  per CA, on its own line because of the passphrase prompt:

  ```bash
  openssl pkey -in ~/ca-restore/sf-lab-ca.key -pubout -out ~/ca-restore/lab.pub \
    && openssl x509 -in ~/sf-pki/sf-lab-ca.pem -pubkey -noout | cmp - ~/ca-restore/lab.pub && echo LAB-KEY-OK
  shred -u ~/ca-restore/* && rmdir ~/ca-restore
  ```

  Result: `LAB-KEY-OK`, `WEB-KEY-OK`, `.pem` hashes on SIEM01 = drive. The first lab attempt failed with
  `bad decrypt … maybe wrong password` (typed passphrase); the copy was byte-identical, so the drill stopped the
  deletion until the passphrase was proven.
- **4 Remove the originals (SIEM01):** `shred -u ~/sf-pki/sf-lab-ca.key ~/sf-pki/web/sf-web-ca.key`;
  `sudo find / -xdev -name sf-lab-ca.key -o -name sf-web-ca.key` → nothing. `.pem` (public) and `.srl` stay on SIEM01;
  the **SIEM01 `.srl` is the live serial counter** (the copies on the drive are a 2026-12-11 snapshot).
  Services unaffected: `rsyslog` and `Splunkd` active, WEB01 → 9997 and GW01 → 6514 `ESTAB`, Splunk Web `303`.
  VM snapshots of SIEM01 are from 2026-12-06, older than both CAs, so no snapshot holds a CA key.
- **5 Remove duplicate service keys (SIEM01):** `~/sf-pki` still held copies of the three service keys. Each copy's
  public-key hash was compared with the deployed file (`/opt/splunk/etc/auth/sf/siem01-s2s.pem` = certificate + key,
  so file hashes cannot match; `/etc/rsyslog.d/tls/siem01-syslog.key`; `/opt/splunk/etc/auth/sf-web/siem01-web.key`),
  with `-passin pass:` so an unexpected encrypted key fails instead of prompting. All three matched
  (`527f03b7…`, `d34bf05a…`, `518ac55d…`), so the copies and the constraint-test `web/evil.crt` were shredded in the
  same block (the block shreds nothing unless all three match). `~/sf-pki` now holds only certificates, CSRs,
  serial files and extension files.
- **Limits:** `shred` cannot guarantee erasure on a virtual disk on an SSD (copy-on-write, wear levelling); remnants
  stay encrypted with the CA passphrase. Re-check that no new SIEM01 snapshot is taken while a CA key is restored.
- **Signing procedure from now on:** unlock the drive → copy only the needed `.key` to `~/ca-restore` (700) on SIEM01 →
  `openssl … -CAkey ~/ca-restore/<ca>.key -CAserial ~/sf-pki/<ca>.srl …` → verify the new certificate →
  `shred -u ~/ca-restore/* && rmdir ~/ca-restore` → copy the updated `.srl` back to the drive → eject the drive.
- **Rollback:** copy the keys from the drive back into `~/sf-pki/` and `~/sf-pki/web/` (mode 600).

## Lessons

1. "TLS works" ≠ "authentication works". Test with a **valid certificate carrying the wrong identity** and keep a
   positive control in the same run, so "not written" cannot be a broken test.
2. A setting being present (or a warning being absent) is not evidence; only a negative test is.
3. Keep host firewall and TLS both: the ossl gap was not exploitable from other hosts only because ufw allowed
   6514 solely from GW01.
4. Parallel path → cut-over → verify → remove old path; measure lag and empty minutes at every restart.
5. Generate keys where they are used; guard every command block with the expected host name.
6. Print certificates one per command before pasting into a GUI; import the CA before any certificate it signed.
7. A CA you add to a browser is trusted for **every** site. Use a separate, name-constrained CA for browser trust and
   prove the constraint with a certificate for a name outside it.
8. Before disabling a "useless" bundled service, measure the error rate and dependent services before and after; in
   Splunk 10 the PostgreSQL sidecar carries the KV store.
9. Restore-test a key backup (passphrase **and** public key = certificate) before deleting the original; a
   byte-identical copy proves nothing about whether anyone can still open it.
