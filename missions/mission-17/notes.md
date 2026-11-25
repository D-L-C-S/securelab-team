# Mission 17 — Linux Says No

**Owner:** rks746  
**Reviewed by:** Pending  
**Date:** 2026-11-11  
**Environment:** Ubuntu 26.04.1 LTS, ARM64 (aarch64).

## Question
Check whether AppArmor is active and inspect loaded profiles. Your instructor may provide a small test profile/application for a controlled denial experiment.

## Prediction

I expected a program confined by an AppArmor profile to be **denied** access to a file that everyone can normally read, while the same file stays readable by an unconfined program, and I expected the denial to appear in the kernel log.

## Experiment

All commands were run inside the VM from `~/securelab`.

### Part A: AppArmor status and profiles

```bash
sudo aa-status | tee evidence/m17_status.txt | head -20
sudo aa-status | tail -25
ls /etc/apparmor.d/ | head -40
which aa-unconfined && sudo aa-unconfined | head -20     # only if the tool exists
```

### Part B: Controlled denial demo

A copy of `grep` is given its own AppArmor profile that allows reading `/etc/hostname` but denies reading `/etc/passwd`. The profile is stored in [`../src/m17_apparmor/usr.local.bin.mygrep`](../src/m17_apparmor/usr.local.bin.mygrep).

```bash
sudo cp /usr/bin/grep /usr/local/bin/mygrep
sudo cp ~/securelab/src/m17_apparmor/usr.local.bin.mygrep /etc/apparmor.d/usr.local.bin.mygrep
sudo apparmor_parser -r /etc/apparmor.d/usr.local.bin.mygrep
sudo aa-status | grep mygrep

{
echo "== allowed: /etc/hostname =="; mygrep . /etc/hostname
echo "== denied: /etc/passwd ==";    mygrep . /etc/passwd
echo "== same file, unconfined grep =="; grep -m2 . /etc/passwd
echo "== kernel log =="; sudo journalctl -k --no-pager | grep -i 'apparmor="DENIED"' | tail -3
} 2>&1 | tee evidence/m17_demo.txt
```

Cleanup afterwards:

```bash
sudo apparmor_parser -R /etc/apparmor.d/usr.local.bin.mygrep
sudo rm /etc/apparmor.d/usr.local.bin.mygrep /usr/local/bin/mygrep
```

No change was needed: the profile loaded as written, including the `abi <abi/4.0>,` line. The system's own `chrome` profile declares `abi <abi/5.0>`, so the parser evidently accepts both versions.

## Observation

### AppArmor status

From my first check (re-run `aa-status` for the final evidence):

```
apparmor module is loaded.
239 profiles are loaded.
161 profiles are in enforce mode.
   /snap/snapd/27710/usr/lib/snapd/snap-confine
   /usr/bin/man
   ...
```

Final check (`evidence/m17_status.txt`, screenshots `m17_01` and `m17_02`): **240 profiles are loaded**. **9 processes have profiles defined**: **8 are in enforce mode** (for example `chronyd`, `cupsd`, `cups-browsed`, `rsyslogd` and `fusermount3`) and **1** (`/usr/bin/gjs-console`) is unconfined although a profile exists for it. No processes are in complain, prompt, kill or mixed mode.

### Denial demo

| Test | Command | Result |
|---|---|---|
| Allowed by the profile | `mygrep . /etc/hostname` | Printed `SecureLab` (the hostname) |
| Denied by the profile | `mygrep . /etc/passwd` | `mygrep: /etc/passwd: Permission denied` |
| Same file, no profile | `grep -m2 . /etc/passwd` | Printed the first two lines (`root:x:0:0:root:/root:/bin/bash` and `daemon:x:1:1:daemon:/usr/sbin:/usr/sbin/nologin`) |
| Kernel log | `journalctl -k \| grep 'apparmor="DENIED"' \| tail -3` | ⚠️ TODO: the last three `DENIED` lines belonged to `fusermount3`, not `mygrep`. Search for the `mygrep` line specifically and paste it (it should show `profile="/usr/local/bin/mygrep"` and `name="/etc/passwd"`). |

`/etc/passwd` is readable by every user under normal Unix permissions, so a denial of this read can only come from AppArmor, not from file ownership or mode.

## One real profile explained

Profile examined: `/etc/apparmor.d/chrome` (screenshot `m17_03_profile_chrome_less.png`).

| Question | Answer |
|---|---|
| Which program does it confine? | Google Chrome, `/opt/google/chrome/chrome` (`profile chrome /opt/google/chrome/chrome`) |
| Mode (enforce or complain) | `flags=(unconfined)`: the profile is attached to the program but does not restrict it |
| Which paths may it read or write? | Only `@{exec_path} mr` (read and memory-map the Chrome executable itself). Nothing else is restricted, because the profile is unconfined |
| Which capabilities or network access does it allow? | None are listed. The one extra rule, `userns,`, permits the program to create user namespaces. `include if exists <local/chrome>` lets an administrator add site-specific rules |
| What does this stop if the program is compromised? | Nothing as shipped. A comment in the file says it exists only to give the application a name instead of the label "unconfined". A compromised Chrome keeps all the rights of its user |

This profile is a useful counter-example to `mygrep`: a profile only protects when it contains restrictions. `mygrep`'s profile allows one file and denies another; Chrome's names the program and restricts nothing.

## Concept

- **Mandatory Access Control (MAC):** access decisions follow a policy set by the administrator, not by the owner of a file. Users and programs cannot loosen it.
- **AppArmor** is path-based MAC. A **profile** attaches to a program and lists the files, capabilities and network access it is allowed. In **enforce** mode violations are blocked and logged; in **complain** mode they are only logged.
- **Discretionary Access Control (DAC):** the ordinary owner/group/other model from Missions 7 and 8. The kernel checks DAC *and* the AppArmor profile; access requires both to allow it.

## Defense

- Keep important network-facing and file-handling programs under **enforce** profiles.
- Build profiles in complain mode first, review the logs, then switch to enforce.
- AppArmor adds a second layer beneath file permissions: it limits what a *compromised* program can do even when its Unix user could do more.

## Verification

- `sudo aa-status | grep mygrep` listed `/usr/local/bin/mygrep` after `apparmor_parser -r` loaded the profile.
- The denied read of `/etc/passwd` by `mygrep`, next to the successful read of the same file by plain `grep`, shows the denial came from the AppArmor profile rather than Unix permissions. ⚠️ TODO: add the kernel `DENIED` line for `mygrep` as supporting evidence.
- Reproduce: follow section 3, Part B.

## Reflection

Without MAC, a compromised program could use every right of its Unix user. The demo shows the profile working at the level of an individual program: the same user, the same file, and two different outcomes depending only on which program asks. 

## Think about it

**Q50. What is AppArmor controlling?**
What a specific *program* may access: files and directories by path, Linux capabilities, network access, and the ability to run other programs, as listed in its profile.

**Q51. How is policy enforcement different from ordinary Unix ownership?**
Unix permissions are decided by the file's owner and mode, and the owner can change them (discretionary). AppArmor policy is set by the administrator and tied to the program, so it applies even when Unix permissions would allow the access, and even to a process running with the user's full rights. In the demo, `/etc/passwd` is world-readable, yet `mygrep` was denied.

**Q52. Why can MAC provide defense in depth?**
If a program is compromised, or file permissions are too generous, the profile is a second barrier that still limits what the program can touch. An attacker has to defeat both the Unix permission check and the AppArmor policy.

## Evidence

- `m17_01_aa_status_summary.png` - 240 profiles loaded
- `m17_02_aa_status_processes_and_profiles.png` - 8 processes in enforce mode, plus the profile list
- `m17_03_profile_chrome_less.png` - the chrome profile in less
- `m17_04_mygrep_denial_demo.png` - mygrep allowed on /etc/hostname, denied on /etc/passwd, plain grep allowed
