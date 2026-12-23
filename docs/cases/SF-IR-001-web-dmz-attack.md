# SF-IR-001: web attack on the DMZ server (lab, 2026-12-08)

Lab case. I ran the attack from the lab's attack segment and then investigated it from the logs, the way I would
work an alert that landed in a queue. No real organisation is involved. Times are UTC; Splunk and every source sync
to NTP.

## Summary

Between 12:25 and 17:20 one host, 192.168.50.10, went after the DMZ web server WEB01 (192.168.60.10): sqlmap, three
nmap runs and XSS against Juice Shop. Nothing was compromised and nothing left the DMZ; GW01 dropped every attempt
to reach other segments or the internet. I rated it Medium: the only reachable service was hit hard, but nothing
landed.

The useful part is what the lab missed. The WAF sat in DetectionOnly for the first 75 minutes, so 398 SQLi requests
and 2 XSS requests reached the applications. The biggest wave, sqlmap at 13:37, raised no alert at all. The three
alerts that did fire (14:45, 16:25, 17:20) had no action configured, so nobody would have been told.

What I would fix first: start new apps with the WAF in blocking mode, give every alert a notification action, and
alert on any blocked egress from the DMZ.

## Scope and sources

2026-12-08 00:00 to 24:00, source 192.168.50.10.

| Source | Index / sourcetype | Used for |
|---|---|---|
| GW01 (OPNsense) | `network` / `opnsense:filterlog` | Allowed and blocked inter-segment traffic |
| WEB01 WAF (ModSecurity + OWASP CRS) | `web` / `modsec:audit:json` | Rule matches, anomaly score, response code |
| WEB01 access log | `web` / `access_combined` | Every request, User-Agent, status |
| Splunk audit | `_audit` | Fired alerts, the SPL each scheduled run executed |
| Splunk scheduler | `_internal` / `scheduler` | When each rule actually ran, result counts |

I had checked the log path before this case: block-log lines on GW01 and events in Splunk matched (1,677 = 1,677).

## Timeline

The order is not the textbook one. SQLi started 2 h 23 min before the first port scan.

| Time | Layer | What happened | Result | Evidence |
|---|---|---|---|---|
| 12:25 to 13:15 | Network | 233 attempts to internet NTP (UDP 123) and a package mirror (TCP 80) | Blocked | filterlog |
| 13:20 | Network | Policy probes: 1.1.1.1:443, GW01 192.168.50.254:443, WEB01:22, SIEM01:9997 | All blocked except WEB01's web ports | filterlog |
| 13:21:24 | Web | `curl/8.21.0` to `/` and `/login.php` | 200 | access log |
| 13:37:53 to 13:37:58 | Web | `sqlmap/1.10.8`, 398 requests in 5 s, `ORDER BY 1` / `ORDER BY 5885` column probing, 28 CRS rules matched | DetectionOnly; vulnerable page answered 302 to login | WAF audit, access log |
| 14:35 to 14:44 | Web | `curl` with an SQLi test string (CRS 942100, anomaly 949110) | 403 | WAF audit |
| 14:45:00 | SIEM | SF-WEB-001 fired | no action | `_audit` |
| 16:00 to 16:09 | Network | Two nmap runs, 659 and 594 ports | Blocked; only 80/443 open | filterlog |
| 16:20 to 16:24 | Network | Third run, 913 ports, 2,109 blocks | Blocked | filterlog |
| 16:25:00 | SIEM | SF-NET-001 fired | no action | `_audit` |
| 16:34, 16:51 | Web | XSS on Juice Shop `/rest/products/search` (CRS 941100/941110/941160/941390) | 200, not blocked | WAF audit, access log |
| 17:02 to 17:18 | Web | Same XSS, 21 requests | 403 | WAF audit, access log |
| 17:20:00 | SIEM | SF-WEB-002 fired | no action | `_audit` |

## Findings

### F1. sqlmap never reached the vulnerable page

All 199 requests to `/vulnerabilities/sqli/` came back 302 to `login.php`. sqlmap didn't send a session cookie, so
DVWA never ran the vulnerable code. That means the session check stopped it, not the WAF. With a valid cookie the
same requests would have gone straight through a WAF that was only logging.

### F2. XSS got through twice

At 16:34 and 16:51 `/rest/products/search` answered 200 and the 941 rules only logged. There was no victim browser,
so no impact, but the payload reached the app. From 17:02 the same requests got 403.

### F3. Segmentation held

The source tried SIEM01, GW01's management address and the internet. Every attempt was dropped and logged. It only
ever reached WEB01 on 80 and 443, which is also all the scans found open.

### F4. The tools said who they were

`sqlmap/1.10.8#stable` and `curl/8.21.0`. Anyone serious changes the User-Agent, so the rules key on CRS matches and
request rate, and the User-Agent is only context.

### F5. No sign of successful exploitation

None of the requests that got 200 belong to the vulnerable SQLi page. Separately, WEB01 itself tried to reach five
addresses on 443 between 16:48:53 and 16:52:52 (50 SYNs, all dropped). All five are AWS eu-west-1 per `ip-ranges.json`.
My first idea was a Docker Hub pull triggered by the `waf-juice` container I recreated at 16:49:33. That didn't hold
up: no pull errors in the Docker journal, Docker Hub resolves to us-east-1, and the same bursts show up on every day
WEB01 was on, container restart or not. F6 has the real answer. Host forensics (files, processes, logons) was out of
scope.

### F6. The daily blocked egress is Ubuntu phoning home

From 12-08 to 12-20 WEB01 made 2 to 8 bursts a day, about 31 SYNs each to 3 to 5 addresses. On 12-20 I captured for
an hour (12:08 to 13:07) on all interfaces and polled `ss` for the owning process:

```
sudo tcpdump -ni any -l 'udp port 53 or (tcp[tcpflags] & tcp-syn != 0 and dst port 443)'
while true; do ss -tnp state syn-sent '( dport = :443 )'; sleep 1; done
```

| Time | Lookup | Answer | Process (pid) | Component |
|---|---|---|---|---|
| 12:15:56 to 12:20:56 | `motd.ubuntu.com` | 5 AWS eu-west-1 addresses | `wget` (12628) | motd-news |
| 12:22:35 to 12:23:51 | `api.snapcraft.io` | Canonical | `snapd` (14802) | snap refresh |
| 12:58:46 to 12:59:45 | `cdn.fwupd.org` | Fastly | `fwupdmgr` (26778) | fwupd metadata |
| 13:01:21 to 13:01:52 | `motd.ubuntu.com` | same 5 addresses | `https` (27673), apt's https method | apt-news (Ubuntu Pro client) |
| 13:01:23 to 13:01:53 | `esm.ubuntu.com` | Canonical | `https` (27733) | Ubuntu Pro ESM check |

The `motd.ubuntu.com` answers are exactly the five addresses dropped on 12-08 at 16:48. The packets left `ens160`
with WEB01's own address, not from a container network. The side effect matters more than the noise: with DMZ
egress closed, unattended security updates on WEB01 have never worked.

![Each blocked burst mapped to its process, the GW01 rule and the fix](img/SF-IR-001/diagram-egress.png)

On 12-20 at 13:27 I disabled `motd-news.timer` and `fwupd-refresh.timer`, held snap refreshes and set
`apt_news=false` (rollback: `systemctl enable --now ...`, `snap refresh --unhold`, `pro config set apt_news=true`).
`update-notifier-motd.timer` is still there and gets checked after its next run.

The 7-hour check after that change was not clean. Blocks to 185.125.190.105 to .110 on 443 came back every hour at
about :20. The journal for 17:20 to 17:30 showed `snapd` starting at 17:24:18 and logging
`Get "https://api.snapcraft.io/api/v1/snaps/sections": ... Client.Timeout exceeded`, so holding refreshes does not
stop the store catalog fetch. `snapd` is socket-activated and no timer starts it. Its start times matched the Wazuh
agent's hourly syscollector run every time, within 1 to 5 seconds (13:22:56 and 13:22:57, 14:23:10 and 14:23:15,
up to 17:24:17 and 17:24:18): the package inventory asks `snapd` for installed snaps and wakes it. WEB01 has no snaps
(`snap list`: none) and Docker comes from the `docker.io` package, so I took a snapshot at 17:48 and purged `snapd` at 17:56
(the `ubuntu-server-minimal` metapackage went with it; it holds no files). `dpkg --audit` was clean afterwards. The
18:24 syscollector run finished without errors and the next 30 minutes had no blocked traffic from WEB01, with
filterlog still arriving (49 events in the last 10 minutes as a positive control).

### F7. The XSS rule's first run executed the wrong search

The `_audit` record for SF-WEB-002 at 17:15:00 shows a leftover check query, not the rule:

```
index=web sourcetype=access_combined source="*waf-juice*" clientip=192.168.90.1 earliest=-10m | stats count by status
```

So the six XSS hits at 17:10 (indexed 1 s later, so lag was not the problem) were skipped. The SPL was fixed and the
17:20 run fired with result_count 1. Nothing compares the live rule with Git automatically; that is the real gap.

## IOC and ATT&CK

| Type | Value | Note |
|---|---|---|
| Source IP | 192.168.50.10 | attack segment, lab test host |
| User-Agent | `sqlmap/1.10.8#stable (https://sqlmap.org)` | |
| User-Agent | `curl/8.21.0` | manual requests |
| URI | `/vulnerabilities/sqli/`, `/login.php` | DVWA |
| URI | `/rest/products/search` | Juice Shop search |
| Rate | 398 requests in 5 s; 913 ports in 5 min | |

| Tactic | Technique | Seen | Detected by |
|---|---|---|---|
| Reconnaissance | T1595.002 Vulnerability Scanning | sqlmap 13:37 | nothing |
| Discovery | T1046 Network Service Discovery | three scans 16:00 to 16:24 | SF-NET-001, 16:25 |
| Initial Access | T1190 Exploit Public-Facing Application | SQLi 14:35, XSS 16:34 to 17:18 | SF-WEB-001 14:45, SF-WEB-002 17:20 |

The NTP and mirror traffic from 12:25 is the test host's own services and is not part of the attack.

## Detection performance

Three of six waves alerted. From the first web attack (13:37:53) to the first alert: 1 h 7 min. The rules run every
5 minutes over the last 5 minutes and need at least 5 hits per source (20 distinct ports for scans).

| Wave | First event | Alert | TTD | Why |
|---|---|---|---|---|
| sqlmap | 13:37:53 | none | | rule not live yet; first scheduler run 14:45:00 |
| SQLi test, blocking | 14:35:34 | 14:45:00 | 9 min 26 s | the 14:40 window had 2 hits, threshold is 5 |
| Scans 1 and 2 | 16:00 | none | | rule not live yet; first run 16:25:00 |
| Scan 3 | 16:20 | 16:25:00 | under 5 min | threshold met in the first window |
| XSS, DetectionOnly | 16:34:28 | none | | 2 and 1 hits, below threshold by design |
| XSS, blocking | 17:02:52 | 17:20:00 | 17 min 8 s | 17:15 run used the wrong SPL (F7) |

![The six waves side by side: WAF mode, result and alert](img/SF-IR-001/diagram-waves.png)

Put side by side, the waves show two separate gaps: the rules were written after the first two waves, and the
threshold left the two DetectionOnly XSS requests out on purpose.

## Recommendations

| # | What | Why | Priority |
|---|---|---|---|
| R1 | Cap the DetectionOnly period for new apps, switch to blocking when tuning is done | 398 SQLi and 2 XSS went through (F1, F2) | High |
| R2 | Give every SF-* alert a notification action | none of the three alerts reached a person | High |
| R3 | Alert on any blocked DMZ egress (SF-NET-002), after R5 removes the known noise | 13 days of blocked egress, no alert (F6) | High |
| R4 | Patch window for WEB01: temporary egress rule with an end time, update, close | unattended updates never run (F6) | High |
| R5 | Turn off call-home services on DMZ servers (motd-news, apt-news, snap refresh, fwupd refresh) | they cause the daily blocks and can hide a real one | Medium |
| R6 | Single-event, low-severity alert on CRS anomaly 949110 in any WAF mode | DetectionOnly XSS stayed under the threshold | Medium |
| R7 | Back-run every new rule over 24 h once; compare live SPL with Git via REST | sqlmap passed before the rule existed; F7 | Medium |
| R8 | Keep rules on rate and CRS matches, use User-Agent for enrichment | User-Agent is trivial to change (F4) | Low |
| R9 | Keep deliberately vulnerable apps in the isolated DMZ only | the session check, not the WAF, stopped sqlmap (F1) | Low |

## Follow-up (2026-12-20)

R5 is done (F6). R3 is live as SF-NET-002: any blocked connection from the DMZ, split into internet and private
destinations, selected by index time like the Windows rules. The 7-day baseline after R5 was zero. A test from WEB01
at 18:36:38 (TCP to 1.1.1.1:443 and to 192.168.80.10:445, both dropped by GW01) fired the alert at 18:40:01 with two
results, 3 min 23 s after the first packet.

## Questions I closed

The blocked internet traffic from 12:25 to 13:15 was NTP to 17 pool addresses and a package mirror on TCP 80, both the
test host's own services. The 13:20 attempts to SIEM01:9997, WEB01:22, GW01:443 and 1.1.1.1:443 were my policy probes,
all blocked.

SF-WEB-001 and SF-NET-001 did not exist yet during the first waves (first runs 14:45 and 16:25). SF-WEB-002 ran the
wrong SPL at 17:15 (F7).

WEB01's recurring 443 traffic is Ubuntu services (F6), disabled on 12-20; the last source, `snapd` woken by the Wazuh
inventory scan, was removed the same evening.

## Evidence

Screenshots are from Splunk Web (UTC). Machine SIDs are masked; lab addresses are kept.

| File | Shows | For |
|---|---|---|
| [01](img/SF-IR-001/01-alerts-fired-2026-12-08.png), [02](img/SF-IR-001/02-alerts-fired-raw.png) | `_audit` alert_fired on 12-08: three alerts, empty `alert_actions` | timeline, detection performance |
| [03](img/SF-IR-001/03-web01-egress-blocked.png) | WEB01 outbound: 9997 to SIEM01 passed, 443 to AWS blocked | F5, F6 |
| [04](img/SF-IR-001/04-xss-hits-index-lag.png), [05](img/SF-IR-001/05-xss-hits-1710.png) | Six XSS hits at 17:10, index lag 1 s | F7 |
| [06](img/SF-IR-001/06-scheduler-sf-web-002.png), [07](img/SF-IR-001/07-scheduler-sf-web-002-runs.png) | Scheduler runs of SF-WEB-002: 0 at 17:15, 1 at 17:20 | F7 |
| [08](img/SF-IR-001/08-audit-1715-wrong-spl.png), [09](img/SF-IR-001/09-audit-1715-wrong-spl-raw.png) | The SPL the 17:15 run actually executed | F7 |
| [10](img/SF-IR-001/10-attack-src-blocked.png), [11](img/SF-IR-001/11-attack-src-blocked-1220.png) | Blocked traffic from 192.168.50.10, 12:20 to 13:25 | F3, questions |
| [12](img/SF-IR-001/12-attack-src-dest-ports.png), [13](img/SF-IR-001/13-ntp-raw-filterlog.png) | Destinations and ports; raw filterlog line `udp ... 32865,123` | questions |

## Query patterns used

```
index=_audit action=alert_fired ss_name="SF-*" earliest="12/08/2026:00:00:00" latest="12/09/2026:00:00:00"
| table _time ss_name severity alert_actions

index=_internal sourcetype=scheduler savedsearch_name="SF-WEB-002" earliest="12/08/2026:17:14:00" latest="12/08/2026:17:26:00"
| table _time scheduled_time status result_count alert_actions

index=_audit action=search info=granted savedsearch_name="SF-WEB-002" earliest="12/08/2026:17:14:00" latest="12/08/2026:17:16:00"
| table _time search

index=web sourcetype=modsec:audit:json earliest="12/08/2026:17:09:00" latest="12/08/2026:17:14:00"
| eval lag=_indextime-_time | stats count min(_indextime) as first_idx max(lag) as max_lag

index=network sourcetype=opnsense:filterlog src_ip=192.168.50.10 action=block earliest="12/08/2026:12:20:00" latest="12/08/2026:13:25:00"
| stats count by dest_ip dest_port
```
