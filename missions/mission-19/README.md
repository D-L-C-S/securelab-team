# Mission 19: Harden the Machine

**Owner:** Rithvik
**Reviewed by:** Rahul
**Snapshot taken before changes:** PRE-HARDEN

## Question
Starting from a default Ubuntu 26.04 install, which exposures and weaknesses can we remove with a small number of documented, reversible changes, and how do we prove each one worked?

## Prediction
Recorded before the run, from the baseline audit: the firewall is inactive, cups and avahi are running although the VM prints and discovers nothing, 175 updates are pending (including a kernel update), and `accept_redirects = 1`. We expected each change to show up as a specific line in the before/after diff.

## Experiment
Baseline first (`tools/baseline-audit.sh m19-before`), then four changes, then a reboot, then the same audit again (`m19-after`) and a `diff`. Nothing was changed before the baseline was saved. A PRE-HARDEN snapshot was taken first as the recovery plan.

| # | Change | Command | Undo |
|---|--------|---------|------|
| 1 | Patch the system | `sudo apt upgrade -y` | Not reversible; restore PRE-HARDEN snapshot |
| 2 | Enable firewall, default-deny incoming, allow only SSH | `sudo ufw allow 22/tcp && sudo ufw --force enable` | `sudo ufw disable` |
| 3 | Disable unused services (printing, mDNS discovery) | `sudo systemctl disable --now cups.socket cups.path cups.service cups-browsed.service avahi-daemon.socket avahi-daemon.service` | `sudo systemctl enable --now <same units>` |
| 4 | Ignore ICMP redirects | `/etc/sysctl.d/99-securelab-hardening.conf` (`accept_redirects = 0`, IPv4 all/default and IPv6 all) | `sudo rm` the file, reboot |

The SSH allow rule was added in the same command before the firewall was enabled, so the remote session was not cut off.

## Observation: before/after checklist

| Item | Before | After |
|------|--------|-------|
| Kernel | 7.0.0-38-generic | 7.0.0-44-generic |
| Upgradable packages | 175 | 0 |
| Firewall (ufw) | inactive | active, deny incoming, allow outgoing, only 22/tcp (v4 and v6) |
| cups / cups-browsed | running, `127.0.0.1:631` and `[::1]:631` listening | inactive, nothing on 631 |
| avahi-daemon | running, UDP 5353 listening on `0.0.0.0` and `[::]` | inactive, nothing on 5353 |
| `net.ipv4.conf.all.accept_redirects` | 1 | 0 |
| Listening sockets | 12 (ssh, DNS stub, chrony, cups, avahi) | 8 (ssh, DNS stub, chrony) |
| Services running | includes avahi, cups, cups-browsed, packagekit | those four gone |

Not changed: SSH still allows password login, X11 forwarding and 6 attempts per connection (see Reflection).

## Concept
Hardening is **least functionality** plus **reduced attack surface**: every running service and open port is code that can have a vulnerability, so we remove what the machine does not need, restrict what remains, and keep the software patched.

## Defense: justification for each change
1. **Patching.** The pending list included security updates for `openssh`, `libc6`, `systemd`, `bind9` libraries and `ca-certificates`, plus a new kernel. Known-fixed vulnerabilities in internet-facing software are the cheapest thing for an attacker to use.
2. **Firewall.** Before, the machine accepted connections on any listening port. Now incoming traffic is denied by default and only SSH, the one service we deliberately use, is allowed. A service that is started later by mistake is no longer reachable from outside.
3. **Disable cups and avahi.** The VM has no printer and needs no local-network discovery. avahi was the only service listening on all interfaces apart from SSH (mDNS, UDP 5353). cups listened on loopback only, so it was not remotely reachable, but it was a privileged daemon doing nothing useful for us.
4. **Ignore ICMP redirects.** A forged redirect can silently change a host's routing table, which enables traffic interception. A host that is not a router has no need to obey them. In our NAT setup the real-world benefit is small, so this is defence in depth, and it shows the sysctl mechanism.

## Verification
- `07-before-after.diff` shows the kernel, firewall, listening-port, service and sysctl differences above.
- `04b-services-state.txt` shows all six units `inactive` before the reboot, and no listener on 631/5353.
- After the reboot the changes were still in place, which proves they are persistent (the unit links were removed, the ufw rule is enabled on startup, and the sysctl file is read at boot).
- SSH from the host still worked after the reboot, so the firewall did not lock us out.
- A few services appear only in the "after" audit (`anacron`, `fprintd`, `geoclue`, `systemd-hostnamed`, `-localed`, `-timedated`). These are on-demand or timer-driven services that happened to be running at audit time and are not a result of our changes. `packagekit` disappeared for the same reason. We did not touch it.

## Reflection
- **Limits of this hardening.** We did not change SSH settings: password authentication is on, X11 forwarding is on and `MaxAuthTries` is 6. Disabling password login would be the next best step, but only after key login is set up, otherwise we risk locking ourselves out.
- Services such as `ModemManager`, `snapd`, `colord` and `fprintd` are still running and probably unnecessary on a VM. We left them because we did not want to guess what depends on them. Each would need its own documented change.
- The after-audit is a snapshot, not a guarantee: new packages and updates will reintroduce drift, so the audit script should be re-run periodically.

## Answers to "Think about it"
**58. Which services are needed?** Only those that serve a purpose on this machine: `ssh` (we administer the VM remotely), `NetworkManager` and `systemd-resolved` (connectivity and DNS), `chrony` (accurate time, which logs and certificates depend on), `rsyslog`/`journald` (logging), `cron` and `unattended-upgrades` (maintenance), plus the desktop session. Printing and mDNS discovery were not needed, so they were disabled. Anything not on this list needs a stated reason to stay.

**59. Which ports should be exposed?** The fewest possible: here only 22/tcp, for SSH. Everything else (DNS stub on 127.0.0.53, chrony on loopback) listens on loopback only and is not reachable from outside. The firewall enforces the policy in addition to the services themselves being configured correctly.

**60. Why is patch management a security control?** Most real attacks use vulnerabilities that already have a fix. Our own audit showed 175 pending updates, including OpenSSH and libc. Applying updates removes known holes, and doing it routinely, rather than once, is what makes it a control. It is also a compensating control for the software we cannot review ourselves.

**61. Why should every hardening change be documented and reversible?** Without documentation nobody can tell which change broke something, or whether a setting is a deliberate choice or a leftover. Reversibility lets us back out a change that breaks a service without a full rebuild, and makes it safe to try changes at all. Together they make the system auditable. A reviewer can see what changed and why, and the next admin can reproduce it. That is why each change above has an undo step and a snapshot sits under the whole set.

## Evidence files
- `evidence/01-baseline-before.txt`: full audit before any change
- `evidence/02-apt-upgrade.txt`: patching output
- `evidence/03-firewall.txt`: ufw enable and resulting rules
- `evidence/04-services-disabled.txt`: disabling cups and avahi
- `evidence/04b-services-state.txt`: all six units inactive
- `evidence/05-sysctl.txt`: `accept_redirects = 0`
- `evidence/06-baseline-after.txt`: full audit after the reboot
- `evidence/07-before-after.diff`: the differences between the two audits
