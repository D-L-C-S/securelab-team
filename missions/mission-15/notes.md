# Mission 15 — The Suspicious Application

**Owner:** rks746  
**Reviewed by:** Pending  
**Date:** 2026-11-11  
**Environment:** Ubuntu 26.04.1 LTS, ARM64 (aarch64).

## Question
Choose a harmless program you wrote or a standard utility. Inspect its process, open files, and network activity. 

## Prediction

I expected a small web server to need only read access to one folder and one local network port, and nothing else: no special privileges, no outbound network, no ability to write files or start other programs.

## Experiment

**Chosen application:** Python's built-in web server (`python3 -m http.server`), serving one file, bound to localhost only. The served file is in [`../src/m15_www/index.html`](../src/m15_www/index.html) and contains the text `hello`.

```bash
cd ~/securelab
mkdir -p www && echo "hello" > www/index.html
cd www
python3 -m http.server 8080 --bind 127.0.0.1 &      # PID 6573
PID=$!; echo $PID
cd ~/securelab

{
ps -p $PID -o pid,ppid,uid,euid,nlwp,%cpu,%mem,cmd
ls -l /proc/$PID/fd
ls -l /proc/$PID/cwd
grep -E 'Name|Uid|Gid|Threads|CapEff' /proc/$PID/status
ss -lntup | grep 8080
lsof -p $PID | head -30
} 2>&1 | tee evidence/m15_inspect.txt

curl -s localhost:8080 | head -5

kill $PID        # cleanup
```

## Observation

| Aspect | What I observed (process PID 6573) |
|---|---|
| Command line | `python3 -m http.server 8080 --bind 127.0.0.1` |
| Identity | `UID = EUID = 1000` and `GID = 1000` (user `vboxuser`, not root) |
| Parent | PPID `4535` (the shell that launched it) |
| Threads | `1` |
| CPU / memory | `0.0 %` CPU, `0.6 %` memory |
| Capabilities | `CapEff: 0000000000000000` (none) |
| Working directory | `/home/vboxuser/securelab/www` |
| Open file descriptors | `0`, `1`, `2` are the terminal `/dev/pts/0`; `3` is a socket (inode 34799), the listening socket |
| Network | One listener: `127.0.0.1:8080` (`LISTEN`, owned by `python3`, `pid=6573`, `fd=3`) |
| Files mapped (`lsof`) | the Python binary `/usr/bin/python3.14`, `libc`, `libssl`, `libcrypto`, `libz`, `libzstd`, `liblzma`, `libbz2`, `libexpat`, the dynamic loader, `locale-archive` and a gconv cache, all system files opened read-only |
| Request test | `curl -s localhost:8080` printed `hello`; the server logged `"GET / HTTP/1.1" 200` |

### Application resource table

| Resource | Used by the application | Actually needed? | Proposed restriction |
|---|---|---|---|
| Files | `www/` as working directory, Python binary and system libraries | Read `www/` and the libraries only | Read-only access to `www/` and the libraries; deny the rest of the home folder and other users' files |
| Network | Inbound TCP on `127.0.0.1:8080` | Yes, inbound on that port | Allow only this listener; **block all outbound connections** |
| Privileges | UID 1000, no capabilities | No extra privileges | Keep the capability set empty; set `no_new_privs` |
| Processes | 1 process, 1 thread | Itself only | **Forbid `exec` of other programs** |
| Write access | Not used for serving | No | Deny writes everywhere |
| CPU / memory | 0.0 % / 0.6 % | A small amount | Cap memory and CPU (cgroup) |

## Concept

- **Least privilege:** a process should have only the access its job requires.
- **Attack surface:** every resource a process can reach (files, ports, privileges, programs it can start) is something an attacker who takes over the process can use.
- **Process credentials** (UID, EUID, GID, capabilities) are visible in `/proc/<PID>/status` and decide what the kernel lets the process do.
- **Sandboxing** confines a process to the resources it needs.

## Defense

### Proposed sandbox policy (a proposal; not enforced in this mission)

1. Read-only access to `~/securelab/www` and the system libraries only.
2. No write access anywhere.
3. Bind only to `127.0.0.1:8080`; no other listeners.
4. No outbound network connections.
5. Empty capability set, with `no_new_privs` set.
6. No execution of other binaries.
7. Syscalls limited (seccomp) to what a simple web server needs.
8. Memory and CPU limits (cgroup).

### Three resources I would restrict, and why

1. **The rest of the home folder.** The server only serves `www/`, but it runs as `vboxuser`, so a compromised process could read everything that user can read (for example `~/.ssh`). Denying it limits the damage.
2. **Outbound network access.** A server that only answers requests has no reason to connect out. Blocking it stops a compromised process from contacting an attacker or attacking other machines.
3. **Execution of other programs.** The server never needs a shell or other tools. Denying `exec` removes the easiest route to running arbitrary commands.

### How this could be enforced on Linux

Mechanisms from this course that could implement the policy: an **AppArmor profile** (Mission 17), **container isolation** with namespaces and cgroup limits (Mission 16), **systemd service sandboxing options** (for example `NoNewPrivileges`, `ProtectHome`, `ReadOnlyPaths`, `CapabilityBoundingSet`, `SystemCallFilter`, `MemoryMax`), and running the service as a dedicated unprivileged user. None of these were applied here.

## Verification

- The observations above come from `evidence/m15_inspect.txt`. They confirm the starting point is already fairly safe: no root, no capabilities, one thread, and a listener reachable only from the VM itself (`127.0.0.1`).
- The functional check passed: `curl` returned `hello` and the server logged a `200` response.
- The proposed restrictions are justified by the table: each denied resource does not appear as needed in the observed behaviour.
- Cleanup: the server is stopped with `kill $PID`. To confirm, `ss -lntup | grep 8080` should print nothing.

## Reflection

The most useful lesson was how small the *needed* footprint is compared with what the process is *allowed* to do. Even this harmless server runs with every right its user has (the whole home directory, outbound network, ability to start programs). Without a sandbox, a bug in it would hand an attacker all of those rights.

## Think about it

**Q44. Which resources does your chosen application actually need?**  
Read access to the served folder, its Python binary and shared libraries, one inbound TCP port on localhost, and a little memory and CPU.

**Q45. Which resources could be denied without breaking its purpose?**  
Write access anywhere, the rest of the home folder, other users' files, outbound network connections, execution of other programs, and every capability.

**Q46. How does least privilege reduce attack surface?**  
Each denied resource is something an attacker cannot use after taking over the process. With the policy above, a compromised web server could still read the one served folder, but it could not read private files, connect out, start a shell or change the system.

## Evidence

- `m15_01_inspect_ps_fd_status.png` - ps, file descriptors, UID, CapEff, listener
- `m15_02_lsof_files_and_listener.png` - the lsof file list
- `m15_03_curl_and_cleanup.png` - curl returns hello, then kill, then nothing left on port 8080
