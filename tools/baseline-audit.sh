#!/usr/bin/env bash
# SECURELAB baseline audit: READ-ONLY. Changes nothing on the system.
# Usage: ./baseline-audit.sh before     -> writes audit-before-<date>.txt
#        ./baseline-audit.sh after      -> writes audit-after-<date>.txt
# Then compare:  diff audit-before-*.txt audit-after-*.txt
# Run inside your own VM only.

LABEL="${1:-baseline}"
OUT="audit-${LABEL}-$(date +%Y%m%d-%H%M%S).txt"
sudo -v || echo "(no sudo: some sections will be empty)"

section() { printf '\n===== %s =====\n' "$1"; }
run() { printf '$ %s\n' "$*"; bash -c "$*" 2>&1; }

{
section "ENVIRONMENT"
run 'date; hostname; whoami'
run 'lsb_release -ds; uname -r; uname -m'

section "ACCOUNTS (root + normal users, UID >= 1000)"
run "awk -F: '\$3==0 || (\$3>=1000 && \$3<60000) {print \$1, \"uid=\"\$3, \"shell=\"\$7}' /etc/passwd"
run 'getent group sudo'
run 'sudo -n awk -F: '"'"'($2=="" ){print $1" HAS EMPTY PASSWORD"}'"'"' /etc/shadow || echo "(needs sudo for shadow check)"'

section "SERVICES RUNNING"
run 'systemctl list-units --type=service --state=running --no-pager --no-legend | awk "{print \$1}"'

section "LISTENING PORTS"
run 'sudo -n ss -lntup || ss -lntu'

section "FIREWALL"
run 'sudo -n ufw status verbose || echo "(needs sudo)"'

section "SSH EFFECTIVE SETTINGS"
run 'sudo -n sshd -T 2>/dev/null | grep -Ei "^(port|permitrootlogin|passwordauthentication|pubkeyauthentication|permitemptypasswords|x11forwarding|maxauthtries|allowusers|listenaddress) " || echo "(sshd not installed or needs sudo)"'

section "UPDATES"
run 'apt list --upgradable 2>/dev/null | tail -n +2 | wc -l'
run 'apt list --upgradable 2>/dev/null | tail -n +2 | head -20'

section "KERNEL PROTECTIONS"
run 'cat /proc/sys/kernel/randomize_va_space'
run 'sysctl kernel.kptr_restrict kernel.dmesg_restrict net.ipv4.ip_forward net.ipv4.conf.all.accept_redirects 2>/dev/null'

section "MANDATORY ACCESS CONTROL"
run 'sudo -n aa-status 2>/dev/null | head -8 || echo "(AppArmor status needs sudo)"'

section "SENSITIVE FILE PERMISSIONS"
run 'ls -l /etc/passwd /etc/shadow /etc/sudoers /etc/ssh/sshd_config'
run 'ls -ld /home/* 2>/dev/null'

section "SETUID BINARIES (/usr)"
run 'find /usr -xdev -perm -4000 -type f 2>/dev/null | sort'

section "FILE CAPABILITIES (/usr/bin /usr/sbin)"
run 'getcap -r /usr/bin /usr/sbin 2>/dev/null || echo "(getcap missing: sudo apt install libcap2-bin)"'

section "WORLD-WRITABLE FILES (/etc and /home)"
run 'find /etc /home -xdev -type f -perm -0002 2>/dev/null | head -20'

section "SCHEDULED JOBS"
run 'ls /etc/cron.d /etc/cron.daily 2>/dev/null; crontab -l 2>/dev/null || echo "(no user crontab)"'

section "END"
} | tee "$OUT"

echo
echo "Saved to: $OUT"
