#!/bin/bash
# CIS batch 1 on sf-edge01 (2026-12-14). Low-risk, file-based, reversible. Backup in /root/sf-cis-b1-backup.
set -euo pipefail
[ "$(hostname)" = sf-edge01 ] || { echo "WRONG HOST: $(hostname)"; exit 1; }
B=/root/sf-cis-b1-backup; mkdir -p -m 700 "$B"
cp -a /etc/fstab /root/.bashrc /etc/default/apport /etc/issue /etc/issue.net "$B"/
cat > /etc/sysctl.d/60-sf-cis.conf <<'X'
net.ipv4.conf.all.send_redirects = 0
net.ipv4.conf.default.send_redirects = 0
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.default.accept_redirects = 0
net.ipv6.conf.all.accept_redirects = 0
net.ipv6.conf.default.accept_redirects = 0
net.ipv4.conf.all.secure_redirects = 0
net.ipv4.conf.default.secure_redirects = 0
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1
net.ipv4.conf.all.accept_source_route = 0
net.ipv4.conf.default.accept_source_route = 0
net.ipv6.conf.all.accept_source_route = 0
net.ipv6.conf.default.accept_source_route = 0
net.ipv4.conf.all.log_martians = 1
net.ipv4.conf.default.log_martians = 1
net.ipv6.conf.all.accept_ra = 0
net.ipv6.conf.default.accept_ra = 0
fs.suid_dumpable = 0
X
sysctl --system >/dev/null
printf '* hard core 0\n' > /etc/security/limits.d/60-sf-cis.conf
sed -i 's/^enabled=1/enabled=0/' /etc/default/apport
systemctl disable --now apport.service
printf 'Authorized access only. Activity on this system is monitored and logged.\n' | tee /etc/issue /etc/issue.net >/dev/null
systemctl mask --now rpcbind.service rpcbind.socket rsync.service
n=$(apt-get -s purge telnet inetutils-telnet ftp tnftp | grep -c '^Purg' || true)
# NOTE 2026-12-14: apt wanted to remove 5 packages (also the metapackage ubuntu-standard), so this guard SKIPPED the purge;
# the message was hidden by `| tail -n 15`. The clients were purged later by hand (batch 3e).
if [ "$n" -eq 4 ]; then apt-get purge -y telnet inetutils-telnet ftp tnftp; else echo "PURGE SKIPPED: $n packages"; fi
chown root:root /etc/crontab /etc/cron.hourly /etc/cron.daily /etc/cron.weekly /etc/cron.monthly /etc/cron.d
chmod og-rwx /etc/crontab /etc/cron.hourly /etc/cron.daily /etc/cron.weekly /etc/cron.monthly /etc/cron.d
[ -e /etc/cron.allow ] || install -o root -g crontab -m 640 /dev/null /etc/cron.allow
[ -e /etc/at.allow ] || install -o root -g root -m 640 /dev/null /etc/at.allow
printf 'install dccp /bin/false\nblacklist dccp\ninstall tipc /bin/false\nblacklist tipc\ninstall rds /bin/false\nblacklist rds\ninstall sctp /bin/false\nblacklist sctp\n' > /etc/modprobe.d/60-sf-cis-net.conf
grep -q ' /dev/shm ' /etc/fstab || echo 'tmpfs /dev/shm tmpfs defaults,nosuid,nodev,noexec 0 0' >> /etc/fstab
findmnt --verify --tab-file /etc/fstab
mount -o remount /dev/shm
grep -q '^umask 027' /root/.bashrc || echo 'umask 027' >> /root/.bashrc
printf 'TMOUT=900\nreadonly TMOUT\nexport TMOUT\n' > /etc/profile.d/60-sf-tmout.sh
printf 'Defaults logfile="/var/log/sudo.log"\n' > /root/60-sf-sudolog
visudo -cf /root/60-sf-sudolog
install -o root -g root -m 440 /root/60-sf-sudolog /etc/sudoers.d/60-sf-sudolog
rm -f /root/60-sf-sudolog
visudo -c
mkdir -p /etc/systemd/journald.conf.d
printf '[Journal]\nSystemMaxUse=1G\nSystemKeepFree=2G\nRuntimeMaxUse=200M\nRuntimeKeepFree=50M\nMaxFileSec=1month\n' > /etc/systemd/journald.conf.d/60-sf-cis.conf
systemctl restart systemd-journald
echo "B1-DONE"
