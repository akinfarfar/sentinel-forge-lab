#!/bin/bash
# CIS batch 3c on sf-edge01 (2026-12-14): NTP in main file, auditd, GRUB parameters. Reboot afterwards.
set -euo pipefail
[ "$(hostname)" = sf-edge01 ] || { echo "WRONG HOST: $(hostname)"; exit 1; }
B=/root/sf-cis-b3c-backup; mkdir -p -m 700 "$B"
cp -a /etc/default/grub /etc/systemd/timesyncd.conf "$B"/
grep -q '^NTP=' /etc/systemd/timesyncd.conf || sed -i -E 's/^#\s*NTP=.*/NTP=169.254.169.254/' /etc/systemd/timesyncd.conf
grep -q '^NTP=169.254.169.254' /etc/systemd/timesyncd.conf
systemctl restart systemd-timesyncd
DEBIAN_FRONTEND=noninteractive apt-get install -y auditd audispd-plugins >/dev/null
systemctl enable --now auditd
find /var/log -type f -perm /0137 -exec chmod g-wx,o-rwx {} +
echo "Log files left: $(find /var/log -type f -perm /0137 | wc -l)"
sed -i -E 's/^GRUB_CMDLINE_LINUX=""$/GRUB_CMDLINE_LINUX="apparmor=1 security=apparmor audit=1 audit_backlog_limit=8192"/' /etc/default/grub
grep -q '^GRUB_CMDLINE_LINUX="apparmor=1 security=apparmor audit=1 audit_backlog_limit=8192"' /etc/default/grub
update-grub 2>&1 | tail -n 2
# grub.cfg separates "linux" and the kernel path with a TAB: match \s, not a space (the live run used a space and printed 0)
N=$(grep -cE '^\s*linux\s.*audit_backlog_limit=8192' /boot/grub/grub.cfg); echo "grub.cfg linux lines with parameters: $N"
[ "$N" -ge 1 ]
echo "B3C-DONE - reboot now"
