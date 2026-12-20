# ADR-0015: CIS baseline for the cloud edge sf-edge01 and its documented exceptions

- **Status:** Accepted
- **Date:** 2026-12-14
- **Deciders:** project owner
- **Related:** [ADR-0003](ADR-0003-a1-no-shielded-instance.md) (cloud edge), [ADR-0014](ADR-0014-wireguard-gw01-edge-tunnel.md)
  (tunnel, edge iptables), [ADR-0012](ADR-0012-wazuh-manager-only-to-splunk.md) (Wazuh SCA as the measurement);
  runbook [SF-03 WAZUH01](../runbooks/SF-03-wazuh01-manager.md), step 12; files in
  [infrastructure/sf-edge01/cis/](../../infrastructure/sf-edge01/cis/README.md).

## Context

The Wazuh agent on `sf-edge01` (OCI A1, 1 OCPU, public IP, SSH from one home /32) runs the SCA policy
*CIS Ubuntu Linux 24.04 LTS Benchmark v1.0.0*. The first scan scored **50 %** (118 of 237 checks failed).
SSH over the public IP is the only routine access path; OCI Console connection is the fallback.
Chasing 100 % would mean repartitioning the boot volume, replacing the image's firewall layout and
changing PAM on a key-only host — each of which risks the only access path for little gain.

## Decision

1. **Apply in batches, lowest risk first**, every change as a separate `60-sf-*` / `20-sf-cis` file with a backup,
   and re-measure with SCA after each batch. sshd changes only with a second session open and `sshd -t` gating the reload.
2. **Batch 3** (AppArmor and auditd boot parameters, PAM, NTP source, log file modes, audit rules) after a read-only
   inspection, one reboot. Audit rules are loaded unlocked first, the loaded count compared with the file, then locked
   with `-e 2`.
3. **Read the check, not the title.** Several checks read only the *main* configuration file or demand an exact
   owner/format; where that costs nothing, the setting is also written where the check looks.
4. **Do not fix** the following 63 checks (final state 2026-12-14, score 76 %: 206 passed / 63 failed / 10 not applicable).
   Each one is an accepted exception with a reason:

| Checks | Topic | Reason | Compensating control |
|---|---|---|---|
| 35510–35513, 35518–35535 (22) | Separate partitions and mount options for /tmp, /home, /var, /var/tmp, /var/log, /var/log/audit | Single-root cloud image; repartitioning the boot volume is high risk for an edge node | Small attack surface (2 listening services), `/dev/shm` noexec applied |
| 35509 | Unused filesystem modules | Check requires blocking `fat` (and `ext`, `fuse`) together; `/boot/efi` is vfat → boot risk | Only needed filesystems are mounted |
| 35539 | All AppArmor profiles enforcing | 9 profiles ship in complain mode; forcing enforce can break services | AppArmor enabled at boot (`apparmor=1 security=apparmor`), 26 profiles enforcing |
| 35540 | Bootloader password | Cloud VM without physical access; would complicate OCI console recovery | OCI IAM controls console access |
| 35619–35624, 35627, 35629–35632, 35634–35639 (17) | ufw / nftables / iptables tool layout and default policies | Deliberate: Oracle image iptables ruleset persisted with `netfilter-persistent`; INPUT ends in `REJECT` (ADR-0014). The checks expect one specific tool layout | OCI NSGs `sf-nsg-ssh` and `sf-nsg-wg` (one /32 each) in front of the host firewall |
| 35591, 35592 | chrony | CIS allows chrony **or** systemd-timesyncd; timesyncd is used (35588 passes) | timesyncd → OCI NTP 169.254.169.254 |
| 35601 | `at` restricted | The check also requires the `at` package to be **installed**; installing it only to pass adds attack surface | `at` absent; `/etc/at.allow` root-only anyway |
| 35694–35696, 35698 | Password aging on existing accounts | Accounts are key-only; an expired or inactive password can block key-based SSH in the PAM account phase | `PasswordAuthentication no`, `AllowUsers ubuntu`, `MaxAuthTries 3`, no passwords set |
| 35710, 35720 | journal-upload / rsyslog remote host | Logs already leave the host | Wazuh agent reads journald and ships over WireGuard |
| 35728, 35729, 35730 | auditd: keep all logs, halt/single when the disk is (nearly) full | Self-inflicted outage on a remote single node. Rotation stays on; `space_left_action = email` (warns via syslog) | Audit logs rotated (bounded size); disk 77 GB |
| 35758, 35759 | AIDE | Duplicate of an existing control; extra load on 1 OCPU | Wazuh syscheck (FIM) reports to WAZUH01 |
| 35736, 35738, 35748 | Audit rules for access / permission changes / kernel modules | **arm64 limit:** the b64 rules must name `creat`, `open`, `chmod`, `lchown`, `create_module`, `query_module`, which do not exist on arm64 (auditctl rejects them) | Same events audited through the `*at` / `finit_module` syscalls (b64) and the full list (b32) |
| 35664 | sudo log file | **Wazuh policy defect (probable):** `Defaults logfile=\S+.log` cannot match with the non-backtracking OS_Regex (`\S+` consumes `.log`); not proven | `Defaults logfile="/var/log/sudo.log"` set, file written (verified) |
| 35675 | pam_pwhistory enabled | **Wazuh policy defect:** wants `password required pam_pwhistory.so`, while 35687–35689 (and the CIS text) want `requisite` on the same line — proven 2026-12-14 | `requisite pam_pwhistory.so remember=24 enforce_for_root use_authtok` |
| 35722 | Log file permissions | **Wazuh policy defect:** OS_Regex `\w` includes `-`, so the Oracle agent log `unified-monitoring-agent.log` (mode 640) matches by its *name* | All `/var/log` files fixed (`find -perm /0137` empty), sysstat `UMASK=0027` |
| 35755 | Audit tools mode | **Wazuh policy defect:** the check fails when the mode is in the compliant list (inverted condition); tools are 755 | Tools 755 root:root (35756/35757 pass) |

## Consequences

- Result: 50 % → **76 %** in one day (first scan 119/118; final 206/63, 279 checks incl. 10 not applicable: GDM,
  Wi-Fi, `/etc/default/login`, AIDE config). Every remaining failure is in the table above.
- Four checks are Wazuh SCA policy defects and three are arm64 limits: a compliance score is evidence to read, not a target.
- Installing auditd and libpam-pwquality made 31 checks evaluable: the score **dropped** before it rose. Compare
  scores only together with `total_checks`.
- `nullok` was removed in the package file `/usr/share/pam-configs/unix`: re-check after `libpam-runtime` upgrades.
- Audit rules are immutable (`-e 2`): rule changes need a reboot.
- `security=` is a legacy kernel parameter (`lsm=` is current); kept because the check looks for it.
- Scan results right after a reboot can be wrong: with socket-activated sshd, `/run/sshd` did not exist until the first
  login, so `sshd -T` failed and the SCA marked 9 sshd checks failed **and** a negative MAC check falsely passed.
  Fixed with `/etc/tmpfiles.d/60-sf-sshd.conf`. A score change must be read together with the changed checks.
- Package upgrades of `openssh-server` may ask about the modified main `sshd_config` (the `PermitRootLogin no` line):
  keep the local version.
- `TMOUT=900` closes idle shells after 15 minutes.
