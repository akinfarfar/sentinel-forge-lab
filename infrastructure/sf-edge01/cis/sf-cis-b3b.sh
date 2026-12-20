#!/bin/bash
# CIS batch 3b (PAM) on sf-edge01 (2026-12-14). Keep a root shell open in a second session.
# Note: pwhistory stays "requisite" (CIS text, SCA 35687-35689); SCA 35675 wants "required" = policy contradiction (ADR-0015).
# The pwquality.conf lines were applied by hand right after this batch (checks read the main file, not pwquality.conf.d).
set -euo pipefail
[ "$(hostname)" = sf-edge01 ] || { echo "WRONG HOST: $(hostname)"; exit 1; }
B=/root/sf-cis-b3b-backup; mkdir -p -m 700 "$B"
cp -a /etc/pam.d /usr/share/pam-configs /etc/security "$B"/
trap 'echo "ERROR - RESTORING"; rm -rf /etc/pam.d /usr/share/pam-configs; cp -a "$B"/pam.d /etc/; cp -a "$B"/pam-configs /usr/share/' ERR
DEBIAN_FRONTEND=noninteractive apt-get install -y libpam-pwquality >/dev/null
printf 'Name: Enable pam_faillock to deny access\nDefault: yes\nPriority: 0\nAuth-Type: Primary\nAuth:\n\t[default=die]\tpam_faillock.so authfail\n' > /usr/share/pam-configs/faillock
printf 'Name: Notify of failed login attempts and reset count upon success\nDefault: yes\nPriority: 1024\nAuth-Type: Primary\nAuth:\n\trequisite\tpam_faillock.so preauth\nAccount-Type: Primary\nAccount:\n\trequired\tpam_faillock.so\n' > /usr/share/pam-configs/faillock_notify
printf 'Name: pwhistory password history checking\nDefault: yes\nPriority: 1024\nPassword-Type: Primary\nPassword:\n\trequisite\tpam_pwhistory.so remember=24 enforce_for_root try_first_pass use_authtok\n' > /usr/share/pam-configs/pwhistory
sed -i 's/ nullok//' /usr/share/pam-configs/unix   # package file: re-check after libpam-runtime upgrades
grep -q '^deny' /etc/security/faillock.conf || printf '\n# Sentinel Forge CIS\ndeny = 5\nunlock_time = 900\neven_deny_root\nroot_unlock_time = 60\n' >> /etc/security/faillock.conf
grep -q '^remember' /etc/security/pwhistory.conf || printf '\n# Sentinel Forge CIS\nremember = 24\nenforce_for_root\n' >> /etc/security/pwhistory.conf
grep -q '^# Sentinel Forge CIS' /etc/security/pwquality.conf || printf '\n# Sentinel Forge CIS\ndifok = 2\nminlen = 14\nminclass = 4\nmaxrepeat = 3\nmaxsequence = 3\ndictcheck = 1\nenforcing = 1\nenforce_for_root\n' >> /etc/security/pwquality.conf
pam-auth-update --enable unix faillock faillock_notify pwhistory pwquality
grep -hvE '^\s*(#|$)' /etc/pam.d/common-auth /etc/pam.d/common-account /etc/pam.d/common-password
echo "B3B-DONE"
