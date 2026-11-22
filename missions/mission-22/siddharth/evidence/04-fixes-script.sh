#!/bin/bash
BK=/root/fix-backup
sudo mkdir -p $BK

echo "=== FIX 1: ASLR (kernel.randomize_va_space) ==="
echo "BEFORE value: $(cat /proc/sys/kernel/randomize_va_space)"
echo "BEFORE stack addresses (3 runs; identical = ASLR off):"; for i in 1 2 3; do grep -m1 '\[stack\]' /proc/self/maps; done
sudo cp -a /etc/sysctl.d/99-secureos-lab.conf $BK/
sudo sed -i 's/^kernel.randomize_va_space *= *0/kernel.randomize_va_space = 2/' /etc/sysctl.d/99-secureos-lab.conf
sudo sysctl --system > /dev/null
echo "AFTER value: $(cat /proc/sys/kernel/randomize_va_space)"
echo "AFTER stack addresses (should differ):"; for i in 1 2 3; do grep -m1 '\[stack\]' /proc/self/maps; done
echo "file now:"; cat /etc/sysctl.d/99-secureos-lab.conf

echo; echo "=== FIX 2: umask ==="
echo "BEFORE umask in a login shell: $(bash -lc umask)"
echo "BEFORE world-writable files in /home:"; find /home -xdev -type f -perm -0002 2>/dev/null
sudo cp -a /etc/profile.d/secureos-lab-umask.sh $BK/
printf '# Hardened: group may read, others get no access (was umask 000).\numask 027\n' | sudo tee /etc/profile.d/secureos-lab-umask.sh > /dev/null
find /home -xdev -type f -perm -0002 -exec chmod o-w {} + 2>/dev/null
echo "AFTER umask in a login shell: $(bash -lc umask)"
echo "AFTER world-writable files in /home (should be none):"; find /home -xdev -type f -perm -0002 2>/dev/null

echo; echo "=== FIX 3: /opt/secureos-lab permissions ==="
ls -ld /opt/secureos-lab; ls -l /opt/secureos-lab
touch /opt/secureos-lab/.probe 2>/dev/null && echo "BEFORE: normal user could CREATE a file here"; rm -f /opt/secureos-lab/.probe
cat /opt/secureos-lab/mock-credentials.txt > /dev/null 2>&1 && echo "BEFORE: normal user could READ mock-credentials.txt"
sudo chmod 755 /opt/secureos-lab
sudo chmod 600 /opt/secureos-lab/mock-credentials.txt
touch /opt/secureos-lab/.probe 2>/dev/null && echo "AFTER: STILL could create (BAD)" || echo "AFTER: create denied (good)"
cat /opt/secureos-lab/mock-credentials.txt > /dev/null 2>&1 && echo "AFTER: STILL could read (BAD)" || echo "AFTER: read denied (good)"
ls -ld /opt/secureos-lab; ls -l /opt/secureos-lab

echo; echo "=== FIX 4: unneeded network services (avahi, cups) ==="
echo "BEFORE listeners:"; sudo ss -lntup | grep -E 'avahi|cups'
sudo systemctl disable --now cups.socket cups.path cups.service cups-browsed.service avahi-daemon.socket avahi-daemon.service 2>&1
echo "AFTER listeners (should be none):"; sudo ss -lntup | grep -E 'avahi|cups' || echo "none"
systemctl is-active cups.service cups-browsed.service avahi-daemon.service
echo "=== END ==="