# sf-edge01 – CIS Ubuntu 24.04 hardening

Measured with the Wazuh agent (004) SCA policy *CIS Ubuntu Linux 24.04 LTS Benchmark v1.0.0* (237 checks).
Decision and exceptions: [ADR-0015](../../../docs/adr/ADR-0015-edge-cis-baseline-and-exceptions.md).
Runbook: [SF-03 WAZUH01](../../../docs/runbooks/SF-03-wazuh01-manager.md), step 12.

| Scan (UTC) | Score | Passed | Failed | Note |
|---|---|---|---|---|
| 2026-12-14 12:27 | 50 | 119 | 118 | First scan after agent install |
| 2026-12-14 15:40 | 46 | 111 | 126 | Right after reboot: 9 sshd checks false-failed (`sshd -T` could not run, `/run/sshd` missing) |
| 2026-12-14 16:00 | 60 | 144 | 93 | After batch 1 (sshd checks back to passed) |
| 2026-12-14 17:49 | 64 | 153 | 84 | After batch 2 (sshd) |
| 2026-12-14 17:59 | 65 | 156 | 81 | Batch 3a (rsyslog, NTP drop-in, apparmor-utils, su, log modes) |
| 2026-12-14 18:04 | 69 | 169 | 74 | Batch 3b (PAM) |
| 2026-12-14 18:09 | 66 | 179 | 89 | Batch 3c + reboot (GRUB, auditd); total 237 → 268: auditd/pwquality made 31 checks evaluable |
| 2026-12-14 18:19 | 72 | 194 | 75 | Batch 3d (audit rules, `-e 2`) |
| 2026-12-14 18:25 | 74 | 201 | 68 | pwquality in the main file, audit files 640 |
| 2026-12-14 18:30 | 75 | 204 | 65 | Batch 3e (main-file / owner fixes, telnet+ftp really purged); 3 pwhistory checks regressed (`required`) |
| 2026-12-14 18:35 | 76 (expected) | 206 | 63 | pwhistory back to `requisite` |

## Triage of the 118 initially failed checks

| Group | Count | Content |
|---|---|---|
| Batch 1 – low risk, applied | 32 | network sysctl, core dumps, apport, banners, rpcbind/rsync masked, telnet/ftp purge (**skipped** by its guard — done in 3e), cron/at permissions, dccp/tipc/rds/sctp blocked, `/dev/shm` noexec, root umask, `TMOUT=900`, sudo log, journald limits |
| Batch 2 – sshd, applied | 9 | `20-sf-cis.sshd.conf`, `PermitRootLogin no` also in the main file, sshd files 600 |
| Batch 3 – inspected, applied | 26 → 22 applied + 4 new exceptions | AppArmor (GRUB), PAM / su / pwquality, timesyncd → OCI NTP, rsyslog/log file modes, auditd + 53 audit rules (`-e 2`) |
| Remaining failed = documented exceptions | 63 | see ADR-0015 (incl. 4 Wazuh-policy defects and 3 arm64 limits) |

## Files

| File | Live path |
|---|---|
| [60-sf-cis.sysctl.conf](60-sf-cis.sysctl.conf) | `/etc/sysctl.d/60-sf-cis.conf` |
| [20-sf-cis.sshd.conf](20-sf-cis.sshd.conf) | `/etc/ssh/sshd_config.d/20-sf-cis.conf` (mode 600) |
| [sf-cis-b1.sh](sf-cis-b1.sh) | batch 1 script as run (backup `/root/sf-cis-b1-backup`) |
| [sf-cis-b2.sh](sf-cis-b2.sh) | batch 2 script as run (backup `/root/sf-cis-b2-backup`, ERR trap restores) |
| [sf-cis-b3a.sh](sf-cis-b3a.sh) … [sf-cis-b3e.sh](sf-cis-b3e.sh) | batch 3 scripts (backups `/root/sf-cis-b3?-backup`); b3c/b3d corrected where the live run needed a follow-up |
| [50-sf-cis.rules](50-sf-cis.rules) | `/etc/audit/rules.d/50-sf-cis.rules` (53 rules, arm64-adapted, mode 640) |
| [99-sf-finalize.rules](99-sf-finalize.rules) | `/etc/audit/rules.d/99-sf-finalize.rules` (`-e 2`) |

Other live files written by the scripts: `/etc/security/limits.d/60-sf-cis.conf`, `/etc/modprobe.d/60-sf-cis-net.conf`,
`/etc/profile.d/60-sf-tmout.sh`, `/etc/sudoers.d/60-sf-sudolog`, `/etc/systemd/journald.conf.d/60-sf-cis.conf`,
`/etc/tmpfiles.d/60-sf-sshd.conf`, `/etc/issue`, `/etc/issue.net`, one `/dev/shm` line in `/etc/fstab`; batch 3:
`/etc/rsyslog.d/00-sf-filemode.conf`, `/etc/systemd/timesyncd.conf.d/60-sf-oci.conf` + `NTP=` in the main file,
`/etc/pam.d/su` (`pam_wheel group=sugroup`), `/usr/share/pam-configs/{faillock,faillock_notify,pwhistory}` + `unix` without `nullok`,
appended blocks in `/etc/security/{faillock,pwhistory,pwquality}.conf`, `/etc/default/grub` (`GRUB_CMDLINE_LINUX`),
`/etc/audit/auditd.conf` (`space_left_action = email`), `/root/.bash_profile`, journald settings in the main `journald.conf`,
`/etc/sysstat/sysstat` `UMASK=0027`. Packages added: apparmor-utils, libpam-pwquality, auditd, audispd-plugins, acl.
Removed: telnet, inetutils-telnet, ftp, tnftp, ubuntu-standard (metapackage; no autoremove orphans).

## Rollback

Restore from the backup directories, delete the `60-sf-*` / `20-sf-cis.conf` files, `systemctl unmask rpcbind.service
rpcbind.socket rsync.service`, `apt install` the purged clients if needed, then `sshd -t && systemctl reload ssh`.
PAM: restore `/root/sf-cis-b3b-backup/{pam.d,pam-configs}` from an open root shell. GRUB: restore `/etc/default/grub`, `update-grub`.
Audit rules are immutable (`-e 2`): delete `50-sf-cis.rules` / `99-sf-finalize.rules` and reboot.
