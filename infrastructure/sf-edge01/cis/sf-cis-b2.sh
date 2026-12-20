#!/bin/bash
# CIS batch 2 (sshd) on sf-edge01 (2026-12-14). Keep a second SSH session open; ERR trap restores on failure.
set -euo pipefail
[ "$(hostname)" = sf-edge01 ] || { echo "WRONG HOST: $(hostname)"; exit 1; }
B=/root/sf-cis-b2-backup; mkdir -p -m 700 "$B"
cp -a /etc/ssh/sshd_config /etc/ssh/sshd_config.d "$B"/
trap 'echo "ERROR - RESTORING"; cp -a "$B"/sshd_config /etc/ssh/sshd_config; rm -f /etc/ssh/sshd_config.d/20-sf-cis.conf' ERR
cat > /etc/ssh/sshd_config.d/20-sf-cis.conf <<'X'
AllowUsers ubuntu
Banner /etc/issue.net
ClientAliveInterval 15
ClientAliveCountMax 3
DisableForwarding yes
LoginGraceTime 60
MACs hmac-sha2-512-etm@openssh.com,hmac-sha2-256-etm@openssh.com,hmac-sha2-512,hmac-sha2-256
MaxStartups 10:30:60
X
grep -qE '^\s*PermitRootLogin\s+no' /etc/ssh/sshd_config || sed -i -E '0,/^#?\s*PermitRootLogin.*/s//PermitRootLogin no/' /etc/ssh/sshd_config
grep -qE '^\s*PermitRootLogin\s+no' /etc/ssh/sshd_config
chmod 600 /etc/ssh/sshd_config /etc/ssh/sshd_config.d/*.conf
printf 'd /run/sshd 0755 root root -\n' > /etc/tmpfiles.d/60-sf-sshd.conf
sshd -t
systemctl reload ssh
sshd -T | grep -E "^(allowusers|banner|clientaliveinterval|clientalivecountmax|disableforwarding|logingracetime|macs|maxstartups|permitrootlogin) "
echo "B2-DONE"
