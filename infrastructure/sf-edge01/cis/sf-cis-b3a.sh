#!/bin/bash
# CIS batch 3a on sf-edge01 (2026-12-14): rsyslog mode, NTP drop-in, apparmor-utils, su restriction, log file modes.
set -euo pipefail
[ "$(hostname)" = sf-edge01 ] || { echo "WRONG HOST: $(hostname)"; exit 1; }
B=/root/sf-cis-b3a-backup; mkdir -p -m 700 "$B"
cp -a /etc/pam.d/su "$B"/; [ -f /etc/sysstat/sysstat ] && cp -a /etc/sysstat/sysstat "$B"/
find /var/log -type f -perm /0137 -printf '%m %p\n' > "$B"/log-perms-before.txt
printf '$FileCreateMode 0640\n' > /etc/rsyslog.d/00-sf-filemode.conf
rsyslogd -N1 2>&1 | tail -n 1
systemctl restart rsyslog
mkdir -p /etc/systemd/timesyncd.conf.d
printf '[Time]\nNTP=169.254.169.254\nFallbackNTP=\n' > /etc/systemd/timesyncd.conf.d/60-sf-oci.conf
systemctl restart systemd-timesyncd
DEBIAN_FRONTEND=noninteractive apt-get install -y apparmor-utils >/dev/null
groupadd -f sugroup
grep -qE '^auth\s+required\s+pam_wheel\.so\s+use_uid\s+group=sugroup' /etc/pam.d/su || sed -i -E '0,/^#\s*auth\s+required\s+pam_wheel\.so\s*$/s//&\nauth       required   pam_wheel.so use_uid group=sugroup/' /etc/pam.d/su
grep -nE '^auth\s+required\s+pam_wheel' /etc/pam.d/su
if grep -q '^UMASK=' /etc/sysstat/sysstat 2>/dev/null; then sed -i 's/^UMASK=.*/UMASK=0027/' /etc/sysstat/sysstat; echo "SYSSTAT-UMASK-0027"; else echo "SYSSTAT-UMASK-MISSING"; fi
echo "Log files to fix: $(wc -l < "$B"/log-perms-before.txt)"
find /var/log -type f -perm /0137 -exec chmod g-wx,o-rwx {} +
echo "Left: $(find /var/log -type f -perm /0137 | wc -l)"
echo "B3A-DONE"
