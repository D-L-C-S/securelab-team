# Mission 22: Siddharth's investigation

**Investigator:** Siddharth
**Target:** instructor-provided "Test Bed" VM (Ubuntu 24.04.5 LTS, kernel 7.0.0-42, hostname VulnerableVM)
**Safety setup:** host-only network (no internet, no bridge), USB off, shared folders none, shared clipboard disabled, snapshot `TESTBED-CLEAN` taken before any change, `TESTBED-FIXED` after.

## 1. Baseline (Q68)
Collected with `tools/baseline-audit.sh` (read-only) before changing anything: `evidence/01-baseline-before.txt`.

- **Users:** one login account, `vboxuser` (uid 1000, in `sudo`, `adm`, `lpadmin`); sudo requires a password; no empty passwords.
- **Services:** 28 running (desktop stack plus avahi, cups, cups-browsed, ModemManager, snapd).
- **Listening ports:** DNS stub on loopback; cups on 127.0.0.1:631; **avahi on all interfaces** (UDP 5353, 41139, 40883). SSH not installed.
- **Firewall:** ufw inactive.
- **Security status:** `randomize_va_space = 0`; 51 upgradable packages; AppArmor 157 profiles loaded, 60 enforcing; SUID list and file capabilities standard; 4 world-writable files in /home.

## 2. Findings, controls and re-tests (Q69-74)

| # | Observation | Class | Control applied | Re-test result |
|---|-------------|-------|-----------------|----------------|
| 1 | ASLR disabled: `kernel.randomize_va_space = 0`, set by `/etc/sysctl.d/99-secureos-lab.conf`. The stack was at the same address (`7ffffffde000`) on 3 runs | isolation / attack surface | set the value to 2 in that file, applied with `sysctl --system` | 3 runs gave 3 different stack addresses; still 2 after reboot |
| 2 | `umask 000` set system-wide by `/etc/profile.d/secureos-lab-umask.sh`, so every new file is world-writable (10 world-writable files in /home, including desktop config files) | confidentiality + integrity (authorization) | `umask 027` in that file; `chmod o-w` on the existing files | login shell reports 0027; after reboot a new file is `-rw-r-----`; no world-writable files left |
| 3 | `/opt/secureos-lab` is `drwxrwxrwx` with no sticky bit: any user can create, rename or delete files in it | integrity / authorization | `chmod 755` | a normal user can no longer create a file there |
| 4 | `/opt/secureos-lab/mock-credentials.txt` is world-readable (`644`) | confidentiality | `chmod 600` | a normal user can no longer read it |
| 5 | avahi-daemon (mDNS) listens on all interfaces; cups and cups-browsed run on a machine with no printer | attack surface | `systemctl disable --now` for the cups and avahi service, socket and path units | no avahi/cups listeners; all units inactive after reboot |
| 6 | Firewall inactive (default accept) | attack surface | `ufw default deny incoming`, enabled at boot | `ufw status`: active, deny incoming, no allow rules; persists after reboot |
| 7 | 51 pending updates (apparmor, glib, krb5, libaudit, dnsmasq and others) | attack surface / integrity | **not remediated**: the isolated VM has no internet | recommendation: patch, then re-audit |

A temporary management rule (TCP 9000-9001 from the host only) was used to move evidence in and out; it was removed afterwards.

## 3. Things checked that are not findings
- `group-admin-daemon.service` runs as root, but belongs to the package `group-service` and the binary is dated March 2024 (stock).
- AppArmor's ~90 "unconfined" entries are Ubuntu 24.04's stock profiles for applications that are not installed.
- `/opt/secureos-lab/unsafe-sudoers-example.txt` is inactive (`sudo -l` shows no NOPASSWD).
- Guest login is enabled in LightDM (package-supplied setting) and auditd is not running: noted under future improvements.
- `/var/lib/secureos-lab` is root-only lab bookkeeping; left untouched.

## 4. How the findings were located
The baseline audit showed ASLR 0, the open avahi ports and the inactive firewall. A second probe grepped the umask and sysctl sources, which led to files named `secureos-lab`; `find / -iname "*secureos*"` listed every such location. Changes were made from a script (`evidence/04-fixes-script.sh`) that prints before and after values.

## 5. Rollback
Original files are backed up in `/root/fix-backup` on the test bed; the whole VM can be restored from snapshot `TESTBED-CLEAN`.

## 6. What became clearer
- DAC defaults matter as much as individual permissions: one `umask` line quietly weakened every file the user created.
- ASLR is invisible until you look at it; the same program's stack address repeating three times made the missing protection concrete.
- Attack surface is about what listens, not what is installed: disabling avahi and cups removed all non-loopback listeners.

## Evidence files
- `evidence/01-baseline-before.txt`: full audit before any change
- `evidence/02-investigation-1.txt`, `03-investigation-2.txt`: targeted probes
- `evidence/04-fixes-script.sh`, `04-fixes-and-retests.txt`: the fixes, with before/after output
- `evidence/05-after-reboot.txt`: full audit plus verification after reboot
