# SF-IR-002: Windows detection validation on WS01 (lab, 2026-12-16, retest 2026-12-20)

Lab case. Every trigger was mine and harmless: a throwaway local user, a stopped forwarder, an encoded `Get-Date`,
a handful of built-in commands. The point was to measure the four Windows rules and then dig into whatever they
missed. Times are UTC.

## Summary

WS01 is a Windows 11 VM (192.168.80.10) with Sysmon and a Splunk Universal Forwarder. All four rules fired on their
triggers, with time to detect between 1 min 55 s and 18 min. Severity is Low: the only event outside my tests that
looked odd (a service SID added to Performance Monitor Users) turned out to be the forwarder's own account.

Two misses were worth the work. A group-membership event that arrived 680 s late never alerted, because the rule
looked at event time. I moved the rules to index-time windows and the repeat test was caught. The second one I only
found while building the timeline: 3,719 events from 12-15 were stamped 6 to 10.9 h in the future, because the VM
clock was wrong when the forwarder first read the event logs. That pointed to a blind spot, and on 12-20 I proved it:
with the clock 2 h ahead, an Administrators add was indexed and never alerted. I changed the upper time bound, added
a rule for future-stamped events, and the retest fired both.

Still open from this case: no alert has a notification action.

## Scope and sources

| Source | Used for |
|---|---|
| `index=wineventlog host=WS01` (Security, Sysmon/Operational, System, Application, PowerShell/Operational, Windows PowerShell), 27,197 events on 12-16 | triggers, process chain, timestamps |
| `index=_audit action=alert_fired` | which alert fired when (8 records on 12-16) |
| `_indextime` against `_time` | delay and clock-skew analysis |
| `sc.exe showsid SplunkForwarder` on WS01 | owner of a service SID |
| my session notes from 12-16 | test times and the order of rule changes |

## Timeline

| Time | What happened | Source |
|---|---|---|
| 12-15 17:01:34 to 17:02:05 | Forwarder's first start: 3,719 older event-log records arrive in 31 s, stamped 12-15 23:04 to 12-16 03:54 (6 to 10.9 h ahead) | wineventlog, `_indextime` |
| 12-16 03:15:18 (stamp) | SYSTEM adds S-1-5-80-972488765-... to S-1-5-32-558 Performance Monitor Users; part of the skewed batch | 4732 |
| 10:30:03 | SF-WAZUH-001 "Wazuh index silent"; splunkd had started at about 10:29 | `_audit` |
| 12:25:52 to 12:26:02 | `sf-test-4732` created, added to Administrators, removed; field discovery, rule not live yet | 4720/4732/4733/4726 |
| 12:33:06 | same test again | 4732 |
| 12:35:01 | SF-WIN-001 "Local Administrators member added" | `_audit` |
| 12:46:58 | forwarder service stopped | notes |
| 13:05:01 | SF-WIN-002 "Windows sensor silent" | `_audit` |
| 13:06:25 | forwarder started; 1,083 backlog events delivered, none lost | wineventlog |
| 13:19:50.842 | `powershell.exe -NoProfile -e RwBlAHQ...` | Sysmon 1, 4688 |
| 13:19:53.611 | decoded script block `Get-Date # SF-WIN-003 test` | 4104 |
| 13:25:00 | SF-WIN-003 "Encoded PowerShell command line" | `_audit` |
| 14:45:01, 16:50:01 | SF-WIN-002 again, not a test: WS01 was suspended | `_audit` |
| 18:22:12, 18:27:21 | two discovery runs, five tools each | Sysmon 1 |
| 18:30:01 | SF-WIN-004 "Discovery command burst", 2 results | `_audit` |
| 18:46:55 to 18:58:08 | forwarder stopped; `sf-test-late` added at 18:46:59, indexed 18:58:19 (lag 680 s) | 4732 |
| | no alert | `_audit` |
| about 19:00 | SF-WIN-001/003/004 switched to index-time windows | notes |
| 19:01:53 | forwarder stopped; `sf-test-late2` added, indexed 19:10:54 (lag 540 s) | 4732 |
| 19:15:00 | SF-WIN-001, late event caught | `_audit` |
| 12-20 14:10:07 to 14:11:21 | WS01 clock +2 h; `sf-test-skew` added and removed; indexed 14:10:39, stamp 16:10:37 | 4732 |
| | no alert, and still none after 16:10:37 (checked 16:21) | `_audit` |
| 12-20 about 14:47 | upper bound `+1d` on SF-WIN-001/003/004; SF-WIN-005 created | `rest` |
| 12-20 15:05:13 to 15:05:24 | clock +2 h again, `sf-test-skew2` added and removed | 4732 |
| 12-20 15:10:00, 15:10:01 | SF-WIN-001 and SF-WIN-005 | `_audit` |

## Findings

### F1. The four rules fire

Each one fired on its first scheduled run after the trigger. None has an alert action; they only show up under
Triggered Alerts.

### F2. A late event was missed, and the fix works

The 4732 at 18:46:59 arrived 680 s late because the forwarder was stopped. SF-WIN-001 was searching the last
6 minutes of `_time`, so by the time the event was indexed it was already outside the window. I changed the rule to
select on index time:

```
... _index_earliest=-6m@m _index_latest=-1m@m      (dispatch range -24h)
```

Repeat at 19:01:53 with a 540 s delay: alert at 19:15:00, 13 min 7 s after the event and 4 min 6 s after indexing.
Stopping the sensor for a few minutes now delays the alert instead of making it disappear.

### F3. 3,719 events stamped in the future

When the forwarder first started on 12-15 it read older records from the event logs. They arrived in one 31-second
burst with `_time` 21,747 to 39,173 s ahead of `_indextime`, across five sourcetypes. Sysmon has none, because I
installed it after the clock was fixed. There is no negative-lag event after 17:02:05.

### F4. The Performance Monitor Users add is the forwarder

The 4732 stamped 03:15:18 adds S-1-5-80-972488765-139171986-783781252-3188962990-3730692313 to S-1-5-32-558.
`sc.exe showsid SplunkForwarder` on WS01 returns the same SID, so it is NT SERVICE\SplunkForwarder adding itself at
install to read performance counters. SF-WIN-001 only watches S-1-5-32-544, so no alert is the right result.

### F5. Sensor-silent alerts were real, and noisy

SF-WIN-002 fired at 14:45 and 16:50 while WS01 was suspended. The 2 h 5 min gap matches the 2 h throttle. The 13:05
alert had been saved with a 60 s throttle by mistake; I fixed that at 13:10. In a lab where VMs get suspended all the
time, this rule needs to know which hosts are meant to be off.

### F6. SF-WAZUH-001 at 10:30 was Splunk starting up

splunkd started at about 10:29 and the rule fired a minute later, before any data had come in. Both health rules now
stay quiet until splunkd has been up for 20 minutes.

### F7. One encoded command, three records

Sysmon 1 and 4688 both have `-e RwBlAHQALQBE...AA==`, parent an interactive powershell.exe. 4104 has the decoded
`Get-Date # SF-WIN-003 test`, and I checked that this is what the Base64 decodes to as UTF-16LE. The 4104 just before
it shows the launcher, `powershell.exe -NoProfile -e $c`. A command line can be obfuscated; 4104 shows what the engine
actually ran, which is why it stays on.

### F8. SF-WIN-004's two results were both mine

The 11-minute window held both PowerShell sessions (18:22:12 and 18:27:21, five tools each), so the rule returned
two rows. `cmd.exe` running `ipconfig` at 18:20:25 is VMware Tools' resume script, one tool, correctly ignored.

### F9. The forwarder makes a lot of process noise

splunkd.exe starts five helpers every minute (splunk-MonitorNoHandle, -admon, -netmon, -powershell, -regmon), and each
shows up in Sysmon 1 and 4688. If I exclude them, it has to be on full path, parent and signature, not the file name,
because a file name is easy to copy.

### F10. Settings the UI said were saved, but weren't

A 60 s throttle instead of 2 h, a wrong cron, and a time range that never saved because Edit Alert needs Advanced
then Apply, which is why the first late-event test still ran the old rule. I also pasted one rule's SPL into another
alert once and restored it. I caught all of these by comparing `| rest /servicesNS/-/-/saved/searches` with Git.

### F11. Proving the clock-ahead blind spot (12-20)

The reasoning: with `latest=now`, an event stamped in the future is outside the search range when it is indexed. Once
its `_time` has passed, the index-time window has already moved on. So the event is never in both at once.

The test, after a snapshot of WS01: stop w32time, clock +2 h at 14:10:07, add `sf-test-skew` (no password) to
Administrators for 5 s, remove it, restore the clock at 14:11:21. The 4732 was indexed at 14:10:39 with `_time`
16:10:37, lag -7,198.6 s. SF-WIN-001 ran at least twice by 14:24 and did not fire, and at 16:21 it still hadn't. The
same SPL returned 0 rows with `latest=now` and 1 row with `latest=+1d`.

### F12. Fix and retest

Before adding a rule I ran a 7-day baseline over `wineventlog`, `web`, `wazuh` and `network` for events more than
5 minutes ahead: 3,780 events, all WS01 (the 3,719 from 12-15 plus 61 from the test). Nothing from GW01, WEB01 or Wazuh.

SF-WIN-001/003/004 now use `-24h` to `+1d`. SF-WIN-002 stays at `now`: it reports a host by `latest(_time)`, and a
future value would hide a host that has gone quiet. New rule SF-WIN-005:

```
index IN (wineventlog, web, wazuh, network) _index_earliest=-6m@m _index_latest=-1m@m
| eval skew=_time-_indextime | where skew>300
| stats count max(skew) as max_skew min(_indextime) as first_idx by host index
```

Every 5 minutes, range `-24h` to `+7d`, one alert per result, throttled 2 h per host, Medium. I first saved the
throttle field as `hosts`, which doesn't exist, so every host would have shared one throttle. The REST check caught it.

Retest at 15:05:13: SF-WIN-001 at 15:10:00 and SF-WIN-005 at 15:10:01, about 4 min 47 s.

![Old and new search window for the late event and the future-stamped event](img/SF-IR-002/diagram-search-window.png)

The two fixes close different holes: selecting by index time catches the late event, and the `+1d` upper bound
catches the future-stamped one. Neither was enough on its own.

## Detection performance

| Rule | Trigger | Alert | TTD | Note |
|---|---|---|---|---|
| SF-WIN-001 | 12:33:06 | 12:35:01 | 1 min 55 s | |
| SF-WIN-001, 680 s late, old rule | 18:46:59 | none | missed | |
| SF-WIN-001, 540 s late, new rule | 19:01:53 | 19:15:00 | 13 min 7 s | 4 min 6 s after indexing |
| SF-WIN-002 | 12:46:58 (UF stopped) | 13:05:01 | 18 min 3 s | 15 min threshold |
| SF-WIN-003 | 13:19:50 | 13:25:00 | 5 min 10 s | |
| SF-WIN-004 | 18:22:12 / 18:27:21 | 18:30:01 | 7 min 49 s / 2 min 40 s | two rows in one run |
| SF-WIN-001, clock +2 h, `latest=now` | 14:10:37 (stamp 16:10:37) | none | missed for good | found with `latest=+1d` |
| SF-WIN-001 + SF-WIN-005, clock +2 h, after fix | 15:05:13 | 15:10:00 / 15:10:01 | 4 min 47 s | |

## ATT&CK (what was simulated)

| Technique | Simulation | Rule |
|---|---|---|
| T1136.001 Create Account: Local Account | `sf-test-*` users (4720) | SF-WIN-001, indirectly |
| T1098.007 Account Manipulation: Additional Local or Domain Groups | Administrators add (4732) | SF-WIN-001 |
| T1562.001 Impair Defenses: Disable or Modify Tools | forwarder stopped | SF-WIN-002 |
| T1059.001 PowerShell, T1027.010 Command Obfuscation | `-e` with Base64 | SF-WIN-003 |
| T1082, T1033, T1016, T1087.001 | systeminfo, whoami, ipconfig, net user, hostname | SF-WIN-004 |
| (data quality) | host clock ahead of the indexer | SF-WIN-005 |

## Recommendations

| # | What | State |
|---|---|---|
| R1 | Upper bound `+1d` on the index-time rules | done 12-20, retested |
| R2 | Rule for future-stamped events (SF-WIN-005) | done 12-20, retested |
| R3 | Notification action on every alert (same as SF-IR-001 R2) | open |
| R4 | Lookup of hosts that are meant to be off; SF-WIN-002 skips them | open |
| R5 | Check the clock before installing a forwarder on a new endpoint | open (onboarding step) |
| R6 | Cut forwarder helper-process noise by full path, parent and signature | open |
| R7 | Compare live alert settings with Git via REST after every change (same as SF-IR-001 R7) | manual for now |
| R8 | Extend SF-WIN-001 to Remote Desktop Users (S-1-5-32-555) and Remote Management Users (S-1-5-32-580) | open |
| R9 | 4104 rule for decoded content with download or in-memory execution patterns | open |

## Questions I closed

Who owns the 03:15 4732? The forwarder's service account, matched by SID (F4).

When did the skew end? Nothing with negative lag after 12-15 17:02:05 (F3).

Why did SF-WIN-004 return two rows? Two real tests in one window (F8).

Do the rules really miss events from a host whose clock is ahead? Yes, for good. Fixed and retested (F11, F12).

## Evidence

Screenshots are from Splunk Web (UTC) and VMware. Machine SIDs are masked except the last part (the RID, e.g.
`-1006`); the forwarder's service SID and built-in group SIDs are kept.

| File | Shows | For |
|---|---|---|
| [01](img/SF-IR-002/01-alerts-fired-2026-12-16.png), [02](img/SF-IR-002/02-alerts-fired-raw.png) | 8 alert_fired records on 12-16 | timeline, F1, F5, F6 |
| [03](img/SF-IR-002/03-ws01-sourcetypes.png) | WS01 data on 12-16 by sourcetype | scope |
| [04](img/SF-IR-002/04-account-events-lag.png), [05](img/SF-IR-002/05-account-event-raw.png) | 4720/4726/4732/4733 with index lag, incl. -30,796 s and 680 s | F2, F3, F4 |
| [06](img/SF-IR-002/06-future-stamped-by-sourcetype.png), [10](img/SF-IR-002/10-skew-last-indexed.png) | 3,719 future-stamped events; last one indexed 12-15 17:02:05 | F3 |
| [07](img/SF-IR-002/07-discovery-groups.png) | discovery tools per parent, 18:10 to 18:31 | F8 |
| [08](img/SF-IR-002/08-encoded-ps-chain.png), [09](img/SF-IR-002/09-encoded-ps-chain-p2.png) | Sysmon 1, 4688 and 4104 around 13:19:50; forwarder helpers | F7, F9 |
| [11](img/SF-IR-002/11-snapshot-pre-clock-test.png) | snapshot WS01-pre-clock-test before the clock test | F11 |
| [12](img/SF-IR-002/12-clock-test-event-lag.png), [13](img/SF-IR-002/13-clock-test-no-alert.png) | test event lag -7,198.6 s; no SF-WIN-001 alert | F11 |
| [14](img/SF-IR-002/14-ab-latest-now-0-rows.png), [15](img/SF-IR-002/15-ab-latest-1d-1-row.png), [16](img/SF-IR-002/16-ab-latest-1d-result.png) | same SPL: `latest=now` 0 rows, `latest=+1d` 1 row | F11 |
| [17](img/SF-IR-002/17-skew-baseline-7d.png) | 7-day baseline over four indexes, WS01 only | F12 |
| [18](img/SF-IR-002/18-sf-win-005-precheck.png), [19](img/SF-IR-002/19-sf-win-005-precheck-range.png) | SF-WIN-005 logic on the last hour: 61 events, 120.0 min | F12 |
| [20](img/SF-IR-002/20-sf-win-005-edit-alert.png), [21](img/SF-IR-002/21-sf-win-005-saved.png) | SF-WIN-005 alert settings and saved search | F12 |
| [22](img/SF-IR-002/22-sf-win-001-range-1d.png), [23](img/SF-IR-002/23-sf-win-003-range-1d.png), [24](img/SF-IR-002/24-sf-win-004-range-1d.png) | `+1d` upper bound on 001/003/004 | F12 |
| [25](img/SF-IR-002/25-rest-check-throttle-typo.png), [26](img/SF-IR-002/26-rest-check-fixed.png) | REST check: `hosts` typo, then fixed | F10, F12 |
| [27](img/SF-IR-002/27-retest-both-alerts.png) | retest: SF-WIN-001 15:10:00, SF-WIN-005 15:10:01 | F12 |
| [28](img/SF-IR-002/28-evening-check-no-late-alert.png) | 16:21: only the 15:10 SF-WIN-001 alert in 6 h | F11 |

## Queries

```
index=_audit action=alert_fired ss_name="SF-*" earliest="12/16/2026:00:00:00" latest="12/17/2026:00:00:00"
| eval t=strftime(_time,"%F %T") | table t ss_name severity alert_actions | sort t

| tstats count where index=* host=WS01 earliest="12/16/2026:00:00:00" latest="12/17/2026:00:00:00" by index sourcetype

index=* host=WS01 (EventCode=4720 OR EventCode=4726 OR EventCode=4732 OR EventCode=4733) earliest="12/16/2026:00:00:00" latest="12/17/2026:00:00:00"
| eval t=strftime(_time,"%F %T"), it=strftime(_indextime,"%T"), lag=_indextime-_time
| table t it lag EventCode Account_Name Security_ID | sort t

index=wineventlog host=WS01 earliest="12/15/2026:00:00:00" latest="12/17/2026:00:00:00"
| eval lag=_indextime-_time | where lag<-60
| stats count min(_time) as first max(_time) as last min(lag) as minlag max(lag) as maxlag min(_indextime) as idx_first max(_indextime) as idx_last by sourcetype

index=wineventlog host=WS01 sourcetype="WinEventLog:Microsoft-Windows-Sysmon/Operational" EventCode=1 earliest="12/16/2026:18:10:00" latest="12/16/2026:18:31:00"
OriginalFileName IN ("whoami.exe","HOSTNAME.EXE","ipconfig.exe","sysinfo.exe","net.exe","net1.exe","nltestrk.exe")
| stats dc(OriginalFileName) as tools values(OriginalFileName) as names min(_time) as first by ParentProcessGuid ParentImage

index=wineventlog host=WS01 (EventCode=1 OR EventCode=4688 OR EventCode=4104) earliest="12/16/2026:13:19:30" latest="12/16/2026:13:21:00"
| eval cmd=coalesce(CommandLine,Process_Command_Line), parent=coalesce(ParentImage,Creator_Process_Name)
| rex field=Message "(?s)Creating Scriptblock text \(\d+ of \d+\):\s+(?<sb>.{0,120})"
| table _time sourcetype EventCode parent cmd sb | sort _time

index IN (wineventlog, web, wazuh, network) earliest=-7d latest=+7d
| eval skew=_time-_indextime | where skew>300
| stats count max(skew) as max_skew min(_indextime) as first_idx max(_indextime) as last_idx by index host sourcetype
```

```
# WS01, admin PowerShell, clock test (take a snapshot first)
Stop-Service w32time
Set-Date -Adjust (New-TimeSpan -Hours 2) | Out-Null
New-LocalUser -Name sf-test-skew -NoPassword | Out-Null
Add-LocalGroupMember -SID S-1-5-32-544 -Member sf-test-skew
Start-Sleep 5
Remove-LocalUser -Name sf-test-skew
Set-Date -Adjust (New-TimeSpan -Hours -2) | Out-Null
Start-Service w32time; w32tm /resync /force

sc.exe showsid SplunkForwarder
```
