
# Mission 22: Final Challenge – Secure the Machine

**Owner:** Anirudh Vuppala  
**Reviewed by:** [Name]  
**Date:** 2026-11-22  
**Environment:** Ubuntu 24.04.5 LTS, x86_64, Linux kernel 7.0.0-42-generic, UTM virtual machine (emulated x86_64)

---

## 1. Question

How can an initially configured Ubuntu system be investigated and hardened using operating-system-level security mechanisms?

The objective was to establish a security baseline, identify potential weaknesses, classify the findings, apply suitable OS-level protections, and verify that the changes were effective.

The investigation covered:

1. Memory protection and ASLR.
2. Software updates and system integrity.
3. Password-aging and authentication policy.
4. Firewall configuration and network exposure.
5. Running services and attack-surface reduction.

---

## 2. Prediction

Before performing the experiments, the following outcomes were expected:

- Enabling ASLR would randomize process memory locations and make memory-based exploitation more difficult.
- Installing available updates would bring outdated packages up to date.
- Configuring password expiration would enforce a maximum password lifetime.
- Enabling UFW with a default-deny incoming policy would restrict unsolicited inbound connections.
- Disabling unnecessary services would reduce the number of active components and the system's attack surface.

These changes were expected to improve the machine's security while preserving its normal functionality.

---

## 3. Experiment

# Part A – Initial System Baseline

The first stage involved understanding the machine's configuration before making any changes.

### A1. Identify the current user

**Command:**

```bash
whoami
```

**Observed output:**

```text
vboxuser
```

This identified the account currently being used.

### A2. Identify the hostname

**Command:**

```bash
hostname
```

**Observed output:**

```text
VulnerableVM
```

### A3. Inspect kernel and architecture information

**Command:**

```bash
uname -a
```

**Observed result:**

```text
Linux VulnerableVM 7.0.0-42-generic ... x86_64 GNU/Linux
```

The machine was running a 64-bit Linux kernel.

### A4. Identify the operating system

**Command:**

```bash
cat /etc/os-release
```

**Relevant output:**

```text
PRETTY_NAME="Ubuntu 24.04.5 LTS"
VERSION_ID="24.04"
VERSION_CODENAME=noble
```

### A5. Inspect network interfaces

**Command:**

```bash
ip addr
```

**Relevant observed output:**

```text
Interface: enp0s1
IPv4 address: 192.168.64.3/24
```

The VM was connected through the UTM virtual network.

### A6. Inspect user identity and group membership

**Command:**

```bash
id
```

**Relevant observed output:**

```text
uid=1000(vboxuser)
gid=1000(vboxuser)
groups=... (sudo) ... (adm) ...
```

The primary account belonged to the `sudo` and `adm` groups.

### A7. Inspect sudo privileges

**Command:**

```bash
sudo -l
```

**Relevant observed output:**

```text
(ALL : ALL) ALL
```

The current user had unrestricted sudo privileges. This was expected for the administrative account used in the lab and was not independently treated as a vulnerability.

### A8. Inspect local user accounts

**Command:**

```bash
cat /etc/passwd
```

**Observation:**

The system contained standard Ubuntu system accounts. The only regular interactive account identified was `vboxuser`, with UID 1000 and `/bin/bash` as its login shell. Other accounts were system accounts, generally configured with non-interactive shells.

### A9. Inspect privileged groups

**Commands:**

```bash
getent group sudo
getent group adm
```

**Relevant observed output:**

```text
sudo:x:27:vboxuser
adm:x:4:syslog,vboxuser
```

This confirmed that `vboxuser` belonged to both groups.

---

# Part B – Network and Service Investigation

### B1. Inspect listening ports and network sockets

**Command:**

```bash
sudo ss -tulnp
```

**Relevant observations:**

```text
UDP 0.0.0.0:5353       avahi-daemon
TCP 127.0.0.1:631      CUPS
TCP [::1]:631          CUPS
TCP/UDP localhost:53   systemd-resolved
```

Avahi was listening on the network for multicast DNS discovery. CUPS was listening only on localhost.

No SSH server listener was identified.

### B2. Inspect initial firewall status

**Command:**

```bash
sudo ufw status verbose
```

**Observed output:**

```text
Status: inactive
```

The UFW firewall was initially inactive.

### B3. Check SSH service status

**Command:**

```bash
systemctl status ssh --no-pager
```

**Observed result:**

```text
Unit ssh.service could not be found.
```

### B4. Check installed SSH packages

**Command:**

```bash
dpkg -l | grep -E 'openssh|ssh'
```

**Observation:**

The system had SSH client-related packages, including `openssh-client`, but no OpenSSH server package was installed.

### B5. Check whether SSH server configuration existed

**Command:**

```bash
ls -l /etc/ssh/sshd_config
```

**Observation:**

The SSH server configuration file was absent.

### B6. List running services

**Command:**

```bash
systemctl list-units --type=service --state=running
```

**Observation:**

The system had approximately 28 running services. These included:

- `avahi-daemon`
- `cups`
- `cups-browsed`
- `systemd-resolved`
- Other standard Ubuntu system services

The running services were reviewed to identify components that were not required for the intended VM environment.

### B7. Inspect Avahi service dependencies

**Command:**

```bash
systemctl list-dependencies --reverse avahi-daemon.service
```

**Observation:**

The reverse dependency listing included `cups-browsed.service` and system targets. This helped establish the relationship between the network discovery and printing services.

### B8. Check printer configuration

**Command:**

```bash
lpstat -t
```

**Observation:**

No printers were configured.

This supported the decision to disable the unused printing discovery service.

---

# Part C – Authentication and File Permission Investigation

### C1. Inspect password-aging policy

**Command:**

```bash
sudo chage -l vboxuser
```

**Relevant initial output:**

```text
Last password change: Nov 10, 2026
Password expires: never
Password inactive: never
Account expires: never
Minimum number of days between password change: 0
Maximum number of days between password change: 99999
Number of days of warning before password expires: 7
```

The account password had effectively been configured not to expire.

### C2. Inspect system-wide password policy defaults

**Command:**

```bash
grep -E 'PASS_MAX_DAYS|PASS_MIN_DAYS|PASS_WARN_AGE|ENCRYPT_METHOD' /etc/login.defs
```

**Relevant output:**

```text
PASS_MAX_DAYS 99999
PASS_MIN_DAYS 0
PASS_WARN_AGE 7
ENCRYPT_METHOD SHA512
```

The default maximum password age was 99,999 days.

### C3. Inspect PAM password configuration

**Command:**

```bash
cat /etc/pam.d/common-password
```

**Relevant observations:**

The configuration included:

```text
pam_pwquality.so retry=3
pam_unix.so obscure use_authtok try_first_pass yescrypt
pam_sss.so use_authtok
```

This showed that password quality checking and Unix password authentication modules were configured.

### C4. Check for password lockout configuration

**Command:**

```bash
grep -R -E 'pam_faillock|pam_tally2|deny=|unlock_time=' /etc/pam.d/
```

**Observed result:**

```text
No matching configuration lines found.
```

This was a preliminary check for common PAM lockout settings, not proof that no other authentication protections existed.

### C5. Inspect sensitive file permissions

**Command:**

```bash
ls -l /etc/passwd /etc/shadow /etc/group /etc/gshadow
```

**Relevant observed permissions:**

```text
/etc/passwd   644 root:root
/etc/shadow   640 root:shadow
/etc/group    644 root:root
/etc/gshadow  640 root:shadow
```

The shadow file was restricted to root and the shadow group.

### C6. Check root account password status

**Command:**

```bash
sudo passwd -S root
```

**Observation:**

```text
root L ...
```

The `L` status indicated that the root account password was locked.

---

# Part D – System Integrity and Security Configuration

### D1. Check for world-writable files

**Command:**

```bash
sudo find /etc /usr /var -xdev -type f -perm -0002 -ls 2>/dev/null
```

**Observed result:**

```text
No matching files found.
```

No world-writable regular files were identified in the searched directories.

### D2. Inspect SUID and SGID executables

**Command:**

```bash
sudo find / -xdev \( -perm -4000 -o -perm -2000 \) -type f -ls 2>/dev/null
```

**Observation:**

The command returned standard Ubuntu SUID/SGID executables. No suspicious additional executable was identified during the initial review.

### D3. Inspect pending software updates

**Command:**

```bash
sudo apt list --upgradable
```

**Initial observation:**

```text
46 packages could be upgraded.
```

The list included packages related to system libraries, AppArmor, Samba components, Snapd, X.Org, Mesa, and other installed software.

### D4. Inspect automatic update configuration

**Command:**

```bash
systemctl status unattended-upgrades --no-pager
```

**Observation:**

```text
Active: active (running)
```

The unattended-upgrades service was enabled and running.

**Additional command:**

```bash
apt-config dump | grep -i 'Unattended-Upgrade'
```

**Relevant output:**

```text
APT::Periodic::Unattended-Upgrade "1";
```

Automatic updates were configured, although pending packages were still present.

### D5. Inspect firewall rules

**Command:**

```bash
sudo nft list ruleset
```

**Observed result:**

```text
No nftables rules were listed.
```

This indicated that no nftables rules were present in the inspected ruleset.

### D6. Inspect kernel security parameters

**Command:**

```bash
sysctl kernel.randomize_va_space kernel.kptr_restrict kernel.dmesg_restrict fs.protected_hardlinks fs.protected_symlinks
```

**Initial output:**

```text
kernel.randomize_va_space = 0
kernel.kptr_restrict = 1
kernel.dmesg_restrict = 1
fs.protected_hardlinks = 1
fs.protected_symlinks = 1
```

The important finding was that ASLR was disabled.

The other inspected parameters already had protective settings enabled.

### D7. Inspect loaded kernel modules

**Command:**

```bash
lsmod
```

**Observation:**

The loaded modules were consistent with the QEMU-based virtual machine environment and its virtual hardware. No suspicious third-party module was identified during the review.

### D8. Inspect scheduled cron jobs

**Command:**

```bash
ls -la /etc/cron.d /etc/cron.daily /etc/cron.hourly /etc/cron.weekly /etc/cron.monthly
```

**Observation:**

The directories contained standard Ubuntu scheduled jobs. The inspected cron directories and scripts were root-owned and were not identified as world-writable.

---

## 4. Security Findings and Classification

The baseline investigation produced five findings selected for remediation.

| Finding | Security observation | Classification |
|---|---|---|
| F01 | ASLR was disabled | Isolation |
| F02 | 46 software package updates were pending | Integrity |
| F03 | Password maximum age was 99,999 days | Authentication |
| F04 | UFW firewall was inactive | Attack surface |
| F05 | Unnecessary Avahi and cups-browsed services were running | Attack surface |

### F01 – ASLR disabled

**Initial condition:**

```text
kernel.randomize_va_space = 0
```

**Risk:**

Without ASLR, process memory locations are less randomized, making it easier for an attacker to predict memory addresses when attempting certain memory-corruption exploits.

**Defense:**

Enable Address Space Layout Randomization through the Linux kernel sysctl interface.

### F02 – Pending software updates

**Initial condition:**

```text
46 packages could be upgraded.
```

**Risk:**

Outdated software may contain known vulnerabilities that could be addressed by available updates.

**Defense:**

Use APT to refresh package metadata and install available updates.

### F03 – Password expiration not configured

**Initial condition:**

```text
Maximum number of days between password change: 99999
Password expires: never
```

**Risk:**

The account had no practical password expiration limit under the existing configuration.

**Defense:**

Configure a maximum password age for the investigated account.

### F04 – Firewall inactive

**Initial condition:**

```text
Status: inactive
```

**Risk:**

The host did not have an active UFW policy to filter incoming connections.

**Defense:**

Enable UFW and configure a default-deny incoming policy.

### F05 – Unnecessary services running

**Initial condition:**

```text
avahi-daemon: active
cups-browsed: active
```

**Risk:**

Unnecessary network discovery and printing services increase the number of running components and may expose additional functionality.

**Defense:**

Disable services that are not required in the VM environment.

---

## 5. Remediation

# F01 – Enable ASLR

**Command used:**

```bash
sudo sysctl -w kernel.randomize_va_space=2
```

**Observed output:**

```text
kernel.randomize_va_space = 2
```

To make the change persistent across reboots, a configuration file was created:

```bash
echo "kernel.randomize_va_space = 2" | sudo tee /etc/sysctl.d/99-security-hardening.conf
```

**Observed output:**

```text
kernel.randomize_va_space = 2
```

The system configuration was then reloaded:

```bash
sudo sysctl --system
```

**Relevant result:**

```text
kernel.randomize_va_space = 2
```

**Verification command:**

```bash
sysctl kernel.randomize_va_space
```

**Verified output:**

```text
kernel.randomize_va_space = 2
```

ASLR was successfully enabled and configured persistently.

# F02 – Install available software updates

The first attempt to upgrade packages encountered HTTP 404 errors from the configured Indian Ubuntu mirror.

**Initial command:**

```bash
sudo apt upgrade
```

**Observed issue:**

```text
404 Not Found
```

The repository configuration was inspected:

```bash
grep -R "in.archive.ubuntu.com" /etc/apt/sources.list /etc/apt/sources.list.d/ 2>/dev/null
```

**Observed output:**

```text
/etc/apt/sources.list.d/ubuntu.sources:
URIs: http://in.archive.ubuntu.com/ubuntu/
```

The repository configuration was edited:

```bash
sudo nano /etc/apt/sources.list.d/ubuntu.sources
```

The URI was changed from:

```text
http://in.archive.ubuntu.com/ubuntu/
```

To:

```text
http://archive.ubuntu.com/ubuntu/
```

Package metadata was refreshed:

```bash
sudo apt update
```

**Observed result:**

Package lists were successfully refreshed using the updated repository configuration.

Available updates were installed:

```bash
sudo apt upgrade
```

**Observed result:**

The upgrade completed successfully.

**Verification command:**

```bash
sudo apt list --upgradable
```

**Verified result:**

```text
No packages available for upgrade.
```

The pending package updates were successfully installed.

# F03 – Configure password expiration

The initial password policy was inspected using:

```bash
sudo chage -l vboxuser
```

The maximum password age was initially 99,999 days.

The policy was changed to 90 days:

```bash
sudo chage -M 90 vboxuser
```

**Observed result:**

The command completed successfully.

**Verification command:**

```bash
sudo chage -l vboxuser
```

**Relevant verified output:**

```text
Maximum number of days between password change: 90
```

The maximum password age for `vboxuser` was successfully changed to 90 days.

This change applied to the investigated account, not automatically to every account on the machine.

# F04 – Enable UFW firewall

The firewall was initially inactive.

The incoming policy was configured to deny connections by default:

```bash
sudo ufw default deny incoming
```

**Observed result:**

```text
Default incoming policy changed to 'deny'
```

The outgoing policy was configured to allow connections:

```bash
sudo ufw default allow outgoing
```

**Observed result:**

```text
Default outgoing policy changed to 'allow'
```

The firewall was enabled:

```bash
sudo ufw enable
```

**Observed result:**

```text
Firewall is active and enabled on system startup
```

**Verification command:**

```bash
sudo ufw status verbose
```

**Verified configuration:**

```text
Status: active

Default: deny (incoming), allow (outgoing), disabled (routed)
```

UFW was successfully enabled with incoming traffic denied by default and outgoing traffic allowed.

# F05 – Disable unnecessary services

The initial service states were checked:

```bash
systemctl is-active avahi-daemon
systemctl is-active cups-browsed
```

**Initial output:**

```text
active
active
```

The printer configuration was checked:

```bash
lpstat -t
```

**Observation:**

No printers were configured.

The unnecessary services were stopped and disabled:

```bash
sudo systemctl disable --now cups-browsed
```

```bash
sudo systemctl disable --now avahi-daemon
```

**Observed result:**

Both services were stopped and disabled successfully.

**Verification command:**

```bash
systemctl is-active cups-browsed avahi-daemon
```

**Verified output:**

```text
inactive
inactive
```

Their startup configuration was also checked:

```bash
systemctl is-enabled avahi-daemon cups-browsed
```

**Verified result:**

Both services were disabled.

This reduced unnecessary service activity and removed automatic network printer and multicast DNS discovery functionality from the VM.

---

## 6. Final Verification

After completing the remediations, the VM was rebooted to verify that persistent changes remained in place.

The following checks were performed again.

### ASLR

```bash
sysctl kernel.randomize_va_space
```

```text
kernel.randomize_va_space = 2
```

### Firewall

```bash
sudo ufw status verbose
```

```text
Status: active
Default: deny (incoming), allow (outgoing), disabled (routed)
```

### Service status

```bash
systemctl is-active avahi-daemon cups-browsed
```

```text
inactive
inactive
```

The persistent ASLR configuration, active firewall, and disabled service states were verified after reboot.

### Final security status

| Finding | Initial state | Final state | Result |
|---|---|---|---|
| ASLR | Disabled (`0`) | Enabled (`2`) | Remediated |
| Software updates | 46 pending | No pending upgrades | Remediated |
| Password expiration | 99,999 days | 90 days | Remediated |
| Firewall | Inactive | Active | Remediated |
| Avahi | Active | Inactive and disabled | Remediated |
| cups-browsed | Active | Inactive and disabled | Remediated |

All five selected findings were addressed and the relevant settings were verified.

---

## 7. Concept

The experiments demonstrated several Secure OS concepts.

### Process isolation and memory protection

ASLR demonstrated how the operating system can randomize process memory locations to make memory-based exploitation more difficult.

### System integrity

Software updates help address known vulnerabilities in installed packages and maintain the integrity of system components.

### Authentication

Password-aging policies provide administrative control over password lifetime.

### Attack surface reduction

Disabling unnecessary services and enabling firewall rules reduce the number of exposed services and network entry points.

### Least privilege

Least privilege appeared repeatedly throughout the investigation. Services that were not required were disabled, and incoming network access was restricted by default.

---

## 8. Defense

| Security weakness | OS-level defense |
|---|---|
| ASLR disabled | Kernel sysctl configuration |
| Pending updates | APT package management |
| Password never expiring | `chage` password-aging utility |
| Firewall inactive | UFW firewall |
| Unnecessary services | systemd service management |

These mechanisms work together as layers of protection rather than relying on one security control.

---

## 9. Reflection

### 1. Which protection mechanism surprised you most?

ASLR was particularly interesting because a single kernel parameter controlled whether process memory addresses were randomized. The system could otherwise appear completely normal while lacking this important memory protection mechanism.

### 2. Which security problem required more than one OS mechanism to solve?

Reducing network exposure benefited from multiple controls. Disabling unnecessary services reduced the number of active network-related components, while enabling UFW provided an additional layer of protection by filtering incoming connections.

### 3. Which experiment made process isolation or memory protection clearer?

The ASLR experiment made memory protection clearer. Changing `kernel.randomize_va_space` from `0` to `2` demonstrated how the operating system can influence process memory layouts to make exploitation more difficult.

### 4. Where did least privilege appear repeatedly?

Least privilege appeared in service management and network security. Services that were not needed were disabled, and incoming network connections were denied by default. These measures reduced unnecessary functionality and exposure.

### 5. What would happen if the kernel itself were compromised?

A compromised kernel would undermine the security guarantees provided by the operating system. An attacker with kernel-level control could potentially bypass access controls, interfere with process isolation, modify system data, and compromise other processes. User-space security mechanisms alone would not be sufficient to protect the system.

---

## 10. Answers to "Think about it"

1. **Which protection mechanism surprised you most?**

   ASLR surprised me because a single kernel configuration parameter could significantly influence the difficulty of exploiting memory-related vulnerabilities.

2. **Which security problem required more than one OS mechanism to solve?**

   Reducing network attack surface benefited from both disabling unnecessary services and configuring firewall rules. These controls complement each other rather than relying on a single defense.

3. **Which experiment made process isolation or memory protection clearer?**

   Enabling ASLR demonstrated how the operating system can randomize process memory locations to make memory-based attacks more difficult.

---

## 11. Evidence files

All screenshots and supporting command outputs should be stored in the `evidence/` subfolder.

Suggested evidence organisation:

| Evidence ID | Suggested filename | Description |
|---|---|---|
| E01 | `E01-system-baseline.png` | OS version, kernel, hostname, and user information |
| E02 | `E02-network-baseline.png` | Network interfaces and listening ports |
| E03 | `E03-aslr-before.png` | Initial ASLR value of 0 |
| E04 | `E04-aslr-after.png` | ASLR enabled with value 2 |
| E05 | `E05-updates-before.png` | Initial list of 46 available package updates |
| E06 | `E06-updates-after.png` | No remaining package upgrades |
| E07 | `E07-password-before.png` | Initial password-aging configuration |
| E08 | `E08-password-after.png` | Password maximum age changed to 90 days |
| E09 | `E09-firewall-before.png` | UFW initially inactive |
| E10 | `E10-firewall-after.png` | UFW active with default incoming deny policy |
| E11 | `E11-services-before.png` | Avahi and cups-browsed initially active |
| E12 | `E12-services-after.png` | Both services inactive and disabled |
| E13 | `E13-reboot-verification.png` | Persistent security settings verified after reboot |

**Note:** The evidence IDs and filenames are suggested labels. Match them to the actual screenshots available in the `evidence/` folder. Do not claim evidence exists if the corresponding screenshot was not saved.

---

## 12. Conclusion

Mission 22 provided practical experience in identifying, classifying, and correcting operating-system security weaknesses.

Five security improvements were implemented and verified:

- Enabled Address Space Layout Randomization.
- Installed available software updates.
- Configured password expiration for the primary user.
- Enabled the UFW firewall with a default-deny incoming policy.
- Disabled unnecessary Avahi and cups-browsed services.

The investigation demonstrated that operating-system security is achieved through multiple complementary mechanisms. No single protection is sufficient on its own. Effective security requires layered defenses, regular verification, and careful configuration of system resources.
