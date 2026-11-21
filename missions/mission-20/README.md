# Mission 20: Secure Remote Access

**Owner:** Rithvik
**Reviewed by:** Rahul
**Date:** 2026-11-18
**Environment:** Ubuntu 26.04.1 LTS, x86_64, VirtualBox VM (NAT, host port 2222 -> guest port 22, bound to 127.0.0.1 on the host). SSH was used only inside the VM / local lab network, never exposed to the public internet.

## Question
What security boundary does a remote login create? What does SSH prove, and what decides what the user can do afterwards?

## Prediction
Recorded after running the experiment (I did not write it down beforehand).

- `ssh localhost` asks to trust the server's host key the first time, then asks for my password.
- After login `whoami` / `id` show the same account (`dlc`, uid 1000) as the local desktop session.
- A login for a user that does not exist is rejected; the client should not reveal whether the user exists.
- Being logged in does not make me root, so `/etc/shadow` stays unreadable.
- Evidence is in the SSH service journal and in the authentication log.

## Experiment
Commands run inside the VM (full outputs in `evidence/`).

Service and port:

```bash
sudo systemctl status ssh --no-pager
ss -lnt | grep ':22' || true
```

Successful local login (`evidence/01-ssh-login.txt`):

```bash
ssh localhost 'whoami; id; echo $SSH_CONNECTION; cat /etc/shadow; ls -ld /root'
```

```text
dlc
uid=1000(dlc) gid=1000(dlc) groups=1000(dlc),4(adm),24(cdrom),27(sudo),30(dip),46(plugdev),100(users),111(lpadmin),114(lxd)
127.0.0.1 56336 127.0.0.1 22
cat: /etc/shadow: Permission denied
drwx------ 5 root root 4096 Nov 18 21:44 /root
```

Failed login for a user that does not exist (`evidence/02-ssh-failed.txt`):

```bash
ssh nosuchuser@localhost
```

```text
nosuchuser@localhost's password: Permission denied, please try again.
nosuchuser@localhost's password: Permission denied, please try again.
nosuchuser@localhost: Permission denied (publickey,password).
```

Login evidence (`evidence/03-journal.txt`, `evidence/04-authlog.txt`):

```bash
journalctl -u ssh --no-pager | tail -25
sudo grep -a sshd /var/log/auth.log | tail -8
```

## Observation
- First connection asked me to trust the ED25519 host key fingerprint (this is the server proving its identity to me); it was then stored in `known_hosts`.
- The password was accepted: the journal shows `Accepted password for dlc from 127.0.0.1 port 56336` followed by `session opened for user dlc(uid=1000)`. My earlier connection from Windows appears as `from 10.0.2.2`, which is the VirtualBox NAT gateway.
- Although I was authenticated, `cat /etc/shadow` failed with `Permission denied` and `/root` is `drwx------ root root`.
- The unknown user got the same generic `Permission denied` the client would see for a real user with a wrong password. The server-side log, however, records `Invalid user nosuchuser` and `Failed password for invalid user`.
- `last` is not installed on Ubuntu 26.04 (login records moved to `wtmpdb`), so the journal and `/var/log/auth.log` were the evidence sources. `grep` needed `-a` because the log file contains binary bytes.
- My account is in the groups `sudo`, `adm` and `lxd`. These are where my privileges after login come from.

## Concept
**Authentication** answers "who are you?". SSH verifies the user (password or key) and also lets the client verify the server through the host key.

**Authorization** answers "what may you do?". It is not handled by SSH itself. After login the shell runs as the account's UID/GID and groups, so ordinary file permissions (DAC), `sudo` rules, capabilities and MAC policy such as AppArmor decide every action.

**Logging** records both outcomes (`Accepted`, `Failed`, `Invalid user`), which lets an administrator reconstruct who connected, from where and when.

## Defense
Controls that make remote access safer (not applied here; the lab only needs local access):

- Prefer key-based authentication and disable password authentication (`PasswordAuthentication no`) to remove password guessing.
- Keep `PermitRootLogin` at `prohibit-password` or `no`; limit who may log in with `AllowUsers` / `AllowGroups`.
- Restrict the listening address / firewall so SSH is reachable only from the lab network (here the VirtualBox forward is bound to 127.0.0.1).
- Keep accounts least-privileged: membership of `sudo` or `lxd` turns a stolen SSH login into administrator access.
- Keep logs and review failed attempts.

## Verification
| Check | Result |
|---|---|
| Successful local SSH login | `Accepted password for dlc`, `session opened for user dlc(uid=1000)` |
| Authenticated user can read `/etc/shadow` | No: `Permission denied` |
| Unknown user login | Rejected; client sees only a generic denial; server logs `Invalid user` |
| Login evidence available | `journalctl -u ssh` and `/var/log/auth.log` |

## Reflection
If SSH were exposed with weak passwords and a highly privileged account, one successful guess would give an attacker everything that account's groups allow, and the logs would be the only way to see it happened. Strong authentication, least-privileged accounts and reviewed logs work together; none is enough alone.

## Answers to "Think about it"

**Q62. What does SSH authenticate?**
It authenticates the user to the server (password or public key) and, through the host key fingerprint, the server to the client. It does not decide what the user may do.

**Q63. After authentication, what determines what the user can do?**
The account's UID, GID and groups together with file permissions (DAC), `sudo`/sudoers rules, capabilities and mandatory access control such as AppArmor, plus any restrictions set in the SSH server configuration. In the experiment, `/etc/shadow` stayed unreadable even though I was logged in.

**Q64. Where would you look for login evidence?**
The SSH service journal (`journalctl -u ssh`), the authentication log (`/var/log/auth.log`), and login records (`last` / `wtmpdb`, not installed by default on Ubuntu 26.04).

## Evidence files
- `evidence/01-ssh-login.txt` - successful local SSH login, `id`, `$SSH_CONNECTION`, denied read of `/etc/shadow`.
- `evidence/02-ssh-failed.txt` - failed login for a non-existent user.
- `evidence/03-journal.txt` - SSH journal showing Accepted, Failed and Invalid user events.
- `evidence/04-authlog.txt` - matching lines from `/var/log/auth.log`.
- `evidence/05-last.txt` - note that `last` is not installed on Ubuntu 26.04.
