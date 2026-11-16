# Mission 09: Too Much Power (Capabilities & Least Privilege)

**Owner:** Anvesh  |  **Reviewed by:** Ani  |  **Date:** 2026-11-15
**Environment:** Ubuntu 26.04.1 LTS, amd64 (x86_64), gcc 15.2.0, flags: n/a (inspection only)

## Question
How can Linux grant a program only the privileges it needs instead of full root, and what privileges and file capabilities does my system already hand out?

## Prediction
I expect `id` to show me as a normal user (uid 1000) in a few groups; `sudo -l` to show I can run any command via sudo as the admin user; `capsh --print` to list a large bounding set of capabilities; and `getcap -r /usr/bin` to reveal only a few binaries carrying one narrow capability (e.g. ping with cap_net_raw) instead of being setuid-root.

## Experiment

### 1. Who am I, and what can I become?
```
$ id
uid=1000(anvesh) gid=1000(anvesh) groups=1000(anvesh),4(adm),24(cdrom),27(sudo),30(dip),46(plugdev),100(users),111(lpadmin),114(lxd)

$ sudo -l
User anvesh may run the following commands on securelab:
    (ALL : ALL) ALL
```

### 2. What capabilities exist, and what does my shell hold?
```
$ capsh --print | head -40
Current: =
Bounding set =cap_chown,cap_dac_override,cap_dac_read_search,cap_fowner,cap_fsetid,
cap_kill,cap_setgid,cap_setuid,cap_setpcap,cap_linux_immutable,cap_net_bind_service,
cap_net_broadcast,cap_net_admin,cap_net_raw,cap_ipc_lock,cap_ipc_owner,cap_sys_module,
cap_sys_rawio,cap_sys_chroot,cap_sys_ptrace,cap_sys_pacct,cap_sys_admin,cap_sys_boot,
cap_sys_nice,cap_sys_resource,cap_sys_time,cap_sys_tty_config,cap_mknod,cap_lease,
cap_audit_write,cap_audit_control,cap_setfcap,cap_mac_override,cap_mac_admin,cap_syslog,
cap_wake_alarm,cap_block_suspend,cap_audit_read,cap_perfmon,cap_bpf,cap_checkpoint_restore
Ambient set =
Securebits: 00/0x0/1'b0 (no-new-privs=0)
uid=1000(anvesh) euid=1000(anvesh)
```

### 3. Which binaries carry narrow capabilities?
```
$ getcap -r /usr/bin 2>/dev/null
/usr/bin/mtr-packet cap_net_raw=ep
/usr/bin/ping cap_net_raw=ep

$ getcap -r /usr/sbin 2>/dev/null
(no file capabilities found)
```

## Observation
My shell's **Current** capability set is empty (`Current: =`): a normal user process holds no capabilities. The **Bounding set** lists ~41 separate capabilities, each a distinct slice of what "root" can do. Only two binaries on the whole system carry a file capability — `/usr/bin/ping` and `/usr/bin/mtr-packet` — and each holds exactly one, `cap_net_raw=ep` (e = effective, p = permitted). Neither is setuid-root. Meanwhile `sudo -l` shows I can still escalate to full root (`ALL : ALL`) on demand, so both the broad model (sudo -> all of root) and the narrow model (one capability per binary) exist side by side.

## Concept
This is **least privilege** implemented with **Linux capabilities**. Traditional Unix is all-or-nothing: a program either runs as an unprivileged user or as root with every power. Capabilities split root into independent units, so a program can be granted only the one power its job needs. ping must open raw sockets to send ICMP, so it is given only `cap_net_raw` instead of full root. This is also **privilege separation**: the authority each component holds is reduced to the minimum.

## Defense
Linux **file capabilities** (set with `setcap`, inspected with `getcap`) attach a narrow privilege to an executable instead of making it setuid-root. The **capability bounding set** caps the maximum any process on the system can ever hold. On this kernel an even narrower mechanism exists: **unprivileged ICMP sockets** controlled by `net.ipv4.ping_group_range`, which lets ordinary users ping with no elevated privilege at all. `no-new-privs` and securebits further restrict how privilege can be gained.

## Verification
Broad baseline (insecure, all-or-nothing): `sudo -l` shows the account can obtain complete root, so any program run that way inherits every power.

Narrow state (secured): `getcap /usr/bin/ping` shows ping holds only `cap_net_raw`, not root. To prove the privilege lives in the file's capability and not in the executable code, I copied ping to my home folder — a plain `cp` does not carry capabilities, so the copy had none:
```
$ getcap /usr/bin/ping
/usr/bin/ping cap_net_raw=ep
$ sysctl net.ipv4.ping_group_range
net.ipv4.ping_group_range = 0   2147483647
$ cp /usr/bin/ping ~/ping-nocap
$ getcap ~/ping-nocap
(empty - the copy has no capabilities)

$ ping -c1 127.0.0.1          # real ping, has cap_net_raw
1 packets transmitted, 1 received, 0% packet loss

$ ~/ping-nocap -c1 127.0.0.1  # copy, no capability
1 packets transmitted, 1 received, 0% packet loss
$ rm ~/ping-nocap
```
Both succeeded. The capless copy still pings because `ping_group_range` (0 - 2147483647) lets any user open ICMP datagram sockets without privilege. So the privilege is clearly bound to the file capability (the copy lost it), and on this kernel ping needs neither root nor even `cap_net_raw` for loopback ICMP — the narrowest possible privilege.

```
BROAD PRIVILEGE (setuid-root / sudo)         NARROW PRIVILEGE (file capability)

        [ ping ]                                    [ ping ]
           |  runs as                                  |  holds only
           v                                           v
   +----------------------+                    +-------------------+
   |     ROOT (uid 0)     |                    |    cap_net_raw    |
   |  = EVERY privilege   |                    |   = 1 privilege   |
   |  chown, mknod,       |                    +-------------------+
   |  load modules,       |                     (cannot chown, load
   |  read any file,      |                      modules or read any
   |  net_raw, ...        |                      file - only raw sockets)
   +----------------------+

   Bug in ping  -->  attacker inherits         Bug in ping  -->  attacker gets
   the WHOLE system                            ONLY raw sockets (tiny blast radius)
```

## Reflection
If capabilities did not exist, ping would have to be **setuid-root**, so a single bug in ping would hand an attacker the entire system. With only `cap_net_raw`, a compromised ping yields nothing but raw-socket access — the blast radius shrinks to one narrow power. With `ping_group_range` it needs no elevated privilege at all, removing the extra attack surface entirely. The broader the privilege a component holds, the larger the damage when it fails.

## Answers to "Think about it"

**25. Why is giving every program root privileges dangerous?**
Root can do anything — read or modify any file, change any account, load kernel modules, disable logging. If a root program is buggy or compromised, the attacker inherits all of that power and nothing contains the damage. It violates least privilege: the program holds far more authority than its task needs, so the blast radius of any single flaw is the whole system.

**26. What is the idea behind a capability?**
Split the single, all-powerful root into many small, independent privileges (cap_net_raw for raw sockets, cap_net_bind_service for low ports, cap_sys_module for loading modules, and so on). A program is granted only the specific capability its job requires rather than all of root. On this system ping carries only cap_net_raw, so even if subverted it cannot change file ownership or load modules.

**27. How can privilege separation reduce the impact of a compromised component?**
By giving each component only the minimum privilege it needs and isolating it, a compromise is contained to that component's small privilege set instead of spreading to the whole system. If ping (holding only cap_net_raw) is exploited, the attacker gains just raw-socket access, not root; the damage stops at that boundary instead of becoming total system control.

## Evidence files
- `01-id.txt` — my user id and group memberships (member of the sudo group).
- `02-sudo-l.txt` — sudo rights: `(ALL : ALL) ALL`, the broad all-or-nothing root path.
- `03-capsh.txt` — process capability sets: empty Current set, full ~41-entry Bounding set, securebits.
- `04-getcap-usrbin.txt` — file capabilities in /usr/bin: ping and mtr-packet with cap_net_raw=ep.
- `05-getcap-usrsbin.txt` — file capabilities in /usr/sbin (none found).
- `06-verify.txt` — verification: ping's capability, ping_group_range, capless-copy test, real vs copied ping.
