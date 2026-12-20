#!/bin/bash
# CIS batch 3e on sf-edge01 (2026-12-14): checks that read the MAIN file or exact owner/format.
set -euo pipefail
[ "$(hostname)" = sf-edge01 ] || { echo "WRONG HOST: $(hostname)"; exit 1; }
B=/root/sf-cis-b3e-backup; mkdir -p -m 700 "$B"
cp -a /root/.bashrc /etc/systemd/journald.conf "$B"/
chown root:root /etc/cron.allow                                   # 35600 wants root root
sed -i -E 's/^umask 027$/umask 0027/' /root/.bashrc               # 35703 wants four digits ...
[ -e /root/.bash_profile ] && cp -a /root/.bash_profile "$B"/ || printf '[ -f ~/.profile ] && . ~/.profile\n' > /root/.bash_profile
grep -q '^umask 0027' /root/.bash_profile || echo 'umask 0027' >> /root/.bash_profile   # ... in .bash_profile too
grep -q '^SystemMaxUse' /etc/systemd/journald.conf || printf 'SystemMaxUse=1G\nSystemKeepFree=2G\nRuntimeMaxUse=200M\nRuntimeKeepFree=50M\nMaxFileSec=1month\n' >> /etc/systemd/journald.conf   # 35708 main file
systemctl restart systemd-journald
grep -E '^umask' /root/.bashrc /root/.bash_profile
stat -c "%a %U:%G %n" /etc/cron.allow
echo "B3E-DONE"
# Then, interactively (review the list; it also removes the metapackage ubuntu-standard):
#   apt-get purge telnet inetutils-telnet ftp tnftp
#   apt-get -s autoremove   -> nothing to remove (checked 2026-12-14)
