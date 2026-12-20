#!/bin/bash
# CIS batch 3d on sf-edge01 (2026-12-14): acl, auditd.conf warning, audit rules, then lock (-e 2).
# Run from the directory holding 50-sf-cis.rules / 99-sf-finalize.rules (the live run wrote them inline).
set -euo pipefail
[ "$(hostname)" = sf-edge01 ] || { echo "WRONG HOST: $(hostname)"; exit 1; }
B=/root/sf-cis-b3d-backup; mkdir -p -m 700 "$B"; cp -a /etc/audit "$B"/
trap 'echo "ERROR - REMOVING RULE FILES"; rm -f /etc/audit/rules.d/50-sf-cis.rules /etc/audit/rules.d/99-sf-finalize.rules; augenrules --load >/dev/null 2>&1 || true' ERR
DEBIAN_FRONTEND=noninteractive apt-get install -y acl >/dev/null
sed -i -E 's/^space_left_action\s*=.*/space_left_action = email/; s/^action_mail_acct\s*=.*/action_mail_acct = root/' /etc/audit/auditd.conf
install -m 640 50-sf-cis.rules /etc/audit/rules.d/50-sf-cis.rules
augenrules --load
FILE=$(grep -cE '^-[aw] ' /etc/audit/rules.d/50-sf-cis.rules); LOADED=$(auditctl -l | grep -cE '^-[aw] ')
echo "in file: $FILE  loaded: $LOADED"
[ "$FILE" -eq "$LOADED" ]
auditctl --signal reload
install -m 640 99-sf-finalize.rules /etc/audit/rules.d/99-sf-finalize.rules
chmod 640 /etc/audit/rules.d/*.rules /etc/audit/auditd.conf   # SCA 35752 (the live run fixed this afterwards with sudo sh -c)
augenrules --load
auditctl -s | grep -E '^enabled'
echo "B3D-DONE"
