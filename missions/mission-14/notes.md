# Mission 14 — What Happened While I Was Away?

**Owner:** rks746  
**Reviewed by:** Pending  
**Date:** 2026-11-11  
**Environment:** Ubuntu 26.04.1 LTS, ARM64 (aarch64).

## Question
Generate a few harmless events in your VM, then inspect recent logs. 

## Prediction

I expected journald to record the failed SSH login, the successful SSH login and the `sudo` command, each with a timestamp, the user and the source. I expected a failed `su` for a non-existent user to leave a log line as well.

## Experiment

Start time was recorded first so the logs could be filtered precisely (`evidence/m14_start.txt`: `Wed Nov 4 01:47:26 PM UTC 2026`). All commands were run inside the VM from `~/securelab`.

**Generate harmless events**

```bash
date | tee evidence/m14_start.txt
logger "SECURELAB test event"
sudo ls /root
ssh localhost            # first a WRONG password, then the correct one, then: exit
su - nosuchuser          # fails on purpose
sudo systemctl restart ssh
```

**Collect the logs**

```bash
journalctl --since "2026-11-04 13:47:00" --no-pager -o short-iso > evidence/m14_events.txt
journalctl _COMM=sshd-session --since "2026-11-04 13:47:00" --no-pager -o short-iso | tee evidence/m14_sshd_auth.txt
journalctl _COMM=sshd --no-pager | tail -30 | tee evidence/m14_sshd.txt
sudo systemctl status ssh --no-pager | tee evidence/m14_sshstatus.txt
last | head -10 | tee evidence/m14_last.txt          # -> "last: command not found"
loginctl list-sessions | tee evidence/m14_sessions.txt
ls /var/log/journal
grep -E "SECURELAB|Failed password|Accepted password|sudo|nosuchuser|Received signal|Server listening" evidence/m14_events.txt
```

## 4. Observation

All times are **UTC** (`+00:00` in the `short-iso` output). My local time (IST) is UTC+5:30.

### Timeline

| # | Time (UTC) | Source | Event | What it tells an investigator |
|---|---|---|---|---|
| 1 | 13:54:34 | `logger` (vboxuser) | `SECURELAB test event` | A user injected a marker line. Shows user, process and time. |
| 2 | 13:55:23 | `sudo` | `vboxuser : TTY=/dev/pts/0 ; PWD=/home/vboxuser/securelab ; USER=root ; COMMAND=/usr/bin/ls /root` | Privileged command run: who, from where, as whom, which command. Session opened and closed in the same second. |
| 3 | 13:56:41 | `sshd-session` | `Failed password for vboxuser from 127.0.0.1 port 54166 ssh2` (preceded at 13:56:39 by a PAM `authentication failure ... rhost=127.0.0.1 user=vboxuser`) | A failed authentication attempt, with the source address and port. |
| 4 | 13:56:47 | `sshd-session` | `Accepted password for vboxuser from 127.0.0.1 port 54166`, then `session opened for user vboxuser(uid=1000)` | Success on the **same port** as the failure, so it was a retry on the same connection. The session starts here. |
| 5 | 13:57:17 | `sshd-session` | `session closed for user vboxuser` (after `syslogin_perform_logout: logout() returned an error`) | End of session. It lasted about 30 seconds (13:56:47 to 13:57:17). |
| 6 | 13:59:00 | `sudo` | `COMMAND=/usr/bin/systemctl restart ssh` | An administrative action that changes a service. |
| 7 | 13:59:01 | `sshd[1090]` | `Received signal 15; terminating.` | The old SSH daemon was stopped by the restart. |
| 8 | 13:59:01 | `sshd[6046]` | `Server listening on 0.0.0.0 port 22` and `on :: port 22` | A new daemon (new PID) started listening. Together with #7 it proves the restart. |
| 9 | 14:09:37 | `sudo` | `COMMAND=/usr/bin/systemctl status ssh --no-pager` | My own evidence collection also appears in the log. Investigating leaves traces. |

### Other observations

- **The failed `su - nosuchuser` left no matching log line.** The terminal showed `su: user nosuchuser does not exist ...`, but my `grep nosuchuser` over the journal found nothing.
- **The journal is persistent.** `ls /var/log/journal` shows a machine-ID directory, and `journalctl _COMM=sshd` shows a `-- Boot ... --` marker with older entries from before a reboot.
- **The source of every SSH event is `127.0.0.1`,** because I connected from the VM to itself.
- **`last` is not installed** on Ubuntu 26.04 (`last: command not found`). `loginctl list-sessions` showed only the two sessions that were active at that time (`tty2` user session and a manager session). The ended SSH session is only visible in the journal.
- **The log line `logout() returned an error`** appeared at logout. I did not investigate the cause.

## Concept

- **Accountability / audit trail:** logs tie actions to a user, a time and a source, so an administrator can answer *who did what, when and from where*.
- **Authentication events:** SSH and PAM record each attempt and its outcome, so a guessing attack (many failures, then success) would be visible.
- **Privileged-action logging:** `sudo` records the exact command, the invoking user and the target user.
- **Timestamps** let events from different sources (`logger`, `sudo`, `sshd-session`, `sshd`) be ordered and correlated.

## Defense

- Keep the **journal persistent** (already the case on this VM) so evidence survives reboots.
- Restrict write access to logs and **forward logs to a remote host**, so a compromised machine cannot erase its own history.
- Enable deeper auditing (for example `auditd`, not used in this mission) to capture events the default journal missed, such as the failed `su`.
- Keep **clocks synchronised** and record the time zone, so timelines from several machines line up.

## Verification

- The failed login (13:56:41), the accepted login (13:56:47), the `sudo` commands (13:55:23 and 13:59:00) and the daemon restart (13:59:01) all appear in `evidence/m14_events.txt` with timestamps, matching the actions I performed in the order I performed them.
- The persistent journal was verified with `ls /var/log/journal` (a machine-ID directory exists) and by the `-- Boot ... --` marker.
- Reproduce: run the commands in section 3 and compare the `grep` output with the timeline above.

## Reflection

Without logs I could not have shown that a failed attempt came before a success, how long the session lasted, or that the SSH service was restarted. The most surprising lesson was how easy it is to look in the wrong place: searching the obvious process name `sshd` silently missed all login events. A control that is missing is not always obvious either, as the failed `su` shows.

## Think about it

**Q41. Which events would be useful during an investigation?**  
Successful and failed logins with the source address, `sudo` and other privilege use, session opens and closes, service starts, stops and restarts, and boot markers. Together they show who did what, when, and from where.

**Q42. Why are timestamps important?**  
They put events from different sources into one order, show how long something lasted (the SSH session lasted about 30 seconds), and let investigators link a cause to an effect. They are only trustworthy if the clock is correct and the time zone is known: these logs are in UTC, not my local IST.

**Q43. What can logs fail to tell you?**  
- Events that were never logged. The failed `su` for a non-existent user left no line I could find.
- What a user did *inside* a session. The log shows that a login happened, not what was typed afterwards.
- Whether a line is genuine. Any user can write arbitrary text with `logger`, and root can edit or delete logs.
- Where to look. The login events were under `sshd-session`, not `sshd`.
- The real origin of a connection, when it is local (`127.0.0.1`) or relayed.

## Evidence files

- `m14_01_ssh_login.png` - logger, sudo ls /root, and ssh localhost failing then succeeding
- `m14_02_su_and_ssh_restart.png` - the failed su - nosuchuser, the ssh restart, and the sshd entries
- `m14_03_ssh_status_last_journal_dir.png` - systemctl status ssh, last: command not found, and the journal directory
- `m14_04_auth_events_grep_sessions.png` - failed and accepted logins, the timeline grep, and loginctl
