# SECURELAB Review Guide (Missions 5-21)

For reviewers and the integrator. Use it together with `.github/pull_request_template.md`.
"Expected" results below are typical on Ubuntu 26.04 / x86_64; if a write-up differs, ask the author to repeat the run and explain why (the handout says one run is never universal).

## Checks for every mission
- README follows `templates/evidence-template.md` (Question, Prediction, Experiment, Observation, Concept, Defense, Verification, Reflection).
- The prediction reads like it was written BEFORE the experiment (and is honestly marked if wrong).
- Commands and their output appear together; screenshots are explained.
- Every numbered "Think about it" question is answered in the author's own words.
- Both the insecure state and the secured state are shown where the mission asks for it.
- Environment recorded (Ubuntu version, arch, gcc version/flags where relevant).
- No compiled binaries, keys or passwords are committed.

## Mission 5: The Race
- Check: several unsynchronized runs (different results), one mutex run, critical section marked in the source.
- Expected: unsynchronized result usually BELOW 2000000 and varies per run; mutex run is exactly 2000000.
- Concept: `counter++` is read-modify-write, not atomic; critical section = the increment; races can become vulnerabilities (e.g. check-then-use / TOCTOU).
- Watch for: compiled with -O0 and -pthread; lock/unlock placed around the increment, not around the whole loop (still correct, but note the performance cost).

## Mission 6: Two Processes Need to Talk
- Check: working pipe output, a message passing vs shared memory comparison, ONE proposed secure-IPC control.
- Concept: pipe = kernel-mediated copy, endpoint is the descriptor (inherited); shared memory = no kernel copy, needs synchronization and permissions on the segment.
- Good controls: restrictive mode (0600) on the endpoint/segment, authenticate the peer (SO_PEERCRED for sockets), validate message length.
- Q18 answer should say BOTH data and endpoint need protection.

## Mission 7: Alice vs Bob
- Check: before/after `ls -l` and `cat` output as Bob (readable before chmod 600, "Permission denied" after).
- Concept: DAC = the OWNER controls access (owner/group/other); least privilege.
- Q20: owner (alice) controls the permission (root can override).
- Watch for: test accounts created only in the VM.

## Mission 8: The Permission Maze
- Check: `getfacl` before and after; `user:bob:r--` entry appears; Bob can read, others still cannot.
- Concept: ACLs give per-user/per-group entries beyond owner/group/other; a `mask` entry appears.
- Paragraph should compare permissions (3 fixed classes) vs ACLs (arbitrary named entries), principle: least privilege / fine-grained authorization.

## Mission 9: Too Much Power
- Check: selected `id`, `sudo -l`, `capsh --print`, `getcap -r /usr/bin` output; diagram of broad vs narrow privilege.
- Concept: root = all-powerful; capabilities split root's powers (e.g. CAP_NET_BIND_SERVICE); privilege separation limits what a compromised component can do.
- Watch for: NO capabilities added to system binaries (the handout forbids it).

## Mission 10: The Dangerous Array
- Check: compiler output, observed behavior, diagram of 16-byte buffer vs 35 bytes copied.
- Expected: memcpy writes 35 bytes into a 16-byte buffer (undefined behavior); on Ubuntu the default stack protector often terminates the program with "stack smashing detected" and an abort, but results vary with flags and compiler version, so the author must record them.
- Concept: buffer overflow, bounds checking, undefined behavior.
- Watch for: NO exploit payloads or shellcode (the handout forbids it).

## Mission 11: Why Didn't the Attack Work?
- Check: checksec output, ASLR value (`/proc/sys/kernel/randomize_va_space`, normally 2), GNU_STACK flags.
- Expected: protected build shows stack canary, NX enabled, PIE enabled; GNU_STACK is RW (no E).
- Concept mapping: ASLR = unpredictable addresses; NX = writable memory cannot be executed; canary = detects stack overwrite before return; defense in depth = no single point of failure.
- Watch for: no exploit development.

## Mission 12: The Secret File
- Check: permission design table, ls output, access tests for Alice (group member) and Bob (not a member).
- Expected: Alice can read incident.txt; Bob is denied at the directory level (750 on secrets/).
- Concept: directory execute (x) bit is needed to traverse; file permission alone is not enough; world-readable file would leak the incident report (confidentiality).

## Mission 13: Can We Trust the File?
- Check: original hash, changed hash, `sha256sum -c` failure ("FAILED" and a warning).
- Concept: hash proves INTEGRITY (change detected), not AUTHENTICITY (who made it); anyone can recompute a hash, so use signatures/HMAC for authenticity.

## Mission 14: What Happened While I Was Away?
- Check: 5-10 event timeline with timestamps from journalctl/last, at least one limitation of logs.
- Good limitations: logs can be deleted or altered by an attacker with root, rotated away, not capturing everything, clock skew.
- Concept: timestamps order events and correlate sources.

## Mission 15: The Suspicious Application
- Check: resource table (files, network, privileges), proposed sandbox policy, at least THREE restricted resources.
- Concept: sandboxing, attack surface, least privilege; policy should be justified by what the app actually needs.

## Mission 16: Build Your First Container Sandbox
- Check: container output (`hello-world`, `uname -a`, `os-release`, `ps`), host vs container diagram, VM vs container table.
- Expected: `ps` inside the container shows only a few processes (own PID namespace); `uname -r` equals the HOST kernel (shared kernel).
- Concept: namespaces isolate what a process SEES (pid, net, mount); cgroups limit what it may USE (CPU, memory, I/O, pids); container is not a VM.
- Watch for: Docker installed per official docs; note that docker group access is effectively root.

## Mission 17: Linux Says No
- Check: `aa-status` output, one profile explained, allowed vs denied evidence if a demo was provided.
- Concept: MAC = policy set by the system/administrator, enforced regardless of file ownership; AppArmor confines per-program by path.
- Q51: ownership/DAC is decided by the file's owner; AppArmor policy is enforced on top, even for root-owned or user-owned files.

## Mission 18: Compare Access-Control Models
- Check: completed table (mechanism / decision basis / example / limitation) and one realistic scenario each for DAC, MAC, RBAC, ACLs, capabilities.
- Q53: DAC = resource owner; Q54: MAC = system administrator/security policy; Q55: RBAC grants permissions to a role ("database administrator") and users are assigned the role.

## Mission 19: Harden the Machine
- Check: baseline BEFORE changes, at least THREE justified changes, verification evidence, reversibility noted.
- Expected evidence: `apt list --upgradable`, running services, `ss -lntup`, `ufw status`, before/after checklist.
- Watch for: no SSH or networking disabled without a recovery plan; snapshot taken first.

## Mission 20: Secure Remote Access
- Check: successful `ssh localhost`, authentication vs authorization explanation, where login evidence appears (journalctl -u ssh, auth log, `last`).
- Concept: SSH authenticates (password or key); after login the account's UID/GID, permissions and sudo rights authorize what the user can do.
- Watch for: SSH NOT exposed to the public internet (NAT port-forward bound to 127.0.0.1 is fine).

## Mission 21: Who Protects the VM?
- Check: diagram application -> guest kernel -> virtual hardware -> hypervisor -> host OS/hardware, plus a paragraph on the VM's extra attack surface.
- Concept: the hypervisor controls virtual hardware; the guest trusts the hypervisor and host (larger TCB); VM escapes, shared clipboard/folders, guest additions and virtual devices add attack surface.

## Mission 22 (Final challenge)
- Check: baseline first, at least five findings each classified (confidentiality, integrity, availability, authentication, authorization, isolation, attack surface), control applied, original condition RE-TESTED, evidence captured, report sections complete (see `final-report/REPORT.md`).
