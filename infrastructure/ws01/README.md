# WS01 — live configuration copies

Windows 11 Enterprise Evaluation (build 26300.9457, 26H2) client on CLIENTS, 192.168.80.10/24 via 192.168.80.254.
Decision: [ADR-0016](../../docs/adr/ADR-0016-windows-endpoint-telemetry.md). Build: [SF-03 WS01 runbook](../../docs/runbooks/SF-03-ws01-windows-uf.md).

| File | Live path on WS01 | Purpose |
|---|---|---|
| `splunkforwarder/sf_ws01_uf/local/outputs.conf` | `C:\Program Files\SplunkUniversalForwarder\etc\apps\sf_ws01_uf\local\` | UF → SIEM01:9997, mTLS client cert CN `ws01-uf`, verifies server CN `siem01`, `useACK` |
| `splunkforwarder/sf_ws01_uf/local/server.conf` | same | Lab CA used to verify SIEM01; management port 8089 disabled |
| `splunkforwarder/sf_ws01_uf/local/inputs.conf` | same | Security, System, Application, PowerShell (2 channels), Sysmon → index `wineventlog`, classic format |

All three files match the live files (`outputs.conf` / `server.conf` 2026-12-15, `inputs.conf` compared line by line 2026-12-16).

SIEM01 side: `ws01-uf` added to `sslCommonNameToCheck` in
[`../siem01/splunk/sf_receiver/local/inputs.conf`](../siem01/splunk/sf_receiver/local/inputs.conf); index
`wineventlog` added to `sf_indexes` (`$SPLUNK_DB/wineventlog/{db,colddb,thaweddb}`, `frozenTimePeriodInSecs = 7776000`
(90 days), `maxTotalDataSizeMB = 5120`). Host firewall: ufw rule `9997/tcp from 192.168.80.10` ("WS01 UF").
GW01: alias `WS01` = 192.168.80.10, LAB_SEG rule "WS01 → SIEM01 Splunk UF" (pass + log, TCP 9997 to `SIEM01`)
placed **above** "Deny lab → private nets".

Not in Git, by design: `etc\auth\sf\*` (private key `ws01-uf.key`, combined `ws01-uf.pem`, CSR; folder
inheritance removed, SYSTEM / Administrators full, `NT SERVICE\SplunkForwarder` read), UF admin password
(`GENRANDOMPASSWORD=1`, never shown), the VM encryption password and the `encryption.*` lines of `WS01.vmx`,
the local `sfadmin` password.

## Windows settings that are not Splunk files

Audit policy (`auditpol`, backup of the previous state in `C:\sf-pkg\auditpol-before.csv`):

| Subcategory | Setting |
|---|---|
| Logon, Credential Validation, Account Lockout, User Account Management, Security Group Management, System Integrity | Success and Failure |
| Process Creation, Audit Policy Change, Authentication Policy Change, Security System Extension, Special Logon, Other Object Access Events | Success |

Registry:

| Key | Value | Why |
|---|---|---|
| `HKLM\SYSTEM\CurrentControlSet\Control\Lsa` | `SCENoApplyLegacyAuditPolicy = 1` | subcategory settings win over legacy categories |
| `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\Audit` | `ProcessCreationIncludeCmdLine_Enabled = 1` | command line in 4688 |
| `HKLM\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging` | `EnableScriptBlockLogging = 1` | 4104 |

Security log maximum size 256 MB (`268435456`).

Sysmon: the **in-box** Windows 11 feature (`Enable-WindowsOptionalFeature -Online -FeatureName Sysmon`), installed
with `sysmon -accepteula -i C:\sf-pkg\sysmonconfig.xml`. Config = SwiftOnSecurity `sysmonconfig-export.xml`
(schema 4.50), SHA256 `055febc600e6d7448cdf3812307275912927a62b1f94d0d933b64b294bc87162`, 123,257 bytes,
checked independently. The in-box Sysmon cannot coexist with the standalone Sysinternals build.

`NT SERVICE\SplunkForwarder` is a member of **Event Log Readers** (S-1-5-32-573): the Sysmon channel ACL allows
only SYSTEM, Administrators, Backup Operators, Server Operators and that group.

Time: time zone `UTC`; `w32time` Automatic, peer `time.windows.com,0x9`;
`HKLM\SYSTEM\CurrentControlSet\Services\W32Time\TimeProviders\NtpClient\SpecialPollInterval = 900` (was 16384 s;
flag `0x1` in `0x9` makes w32time use this value, so a missed sync at boot left the clock unsynchronised for hours).
