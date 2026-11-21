# Mission 18: Compare Access-Control Models

**Owner:** Rithvik
**Reviewed by:** Rahul
**Date:** 2026-11-18
**Environment:** Ubuntu 26.04.1 LTS, x86_64, VirtualBox VM. No new experiment: this mission builds a conceptual map from observations in Missions 7, 8, 9 and 20 and from the baseline audit of this VM.

## Question
How do DAC, ACLs, MAC, RBAC and capabilities differ in who makes the access decision and what each one is good and bad at?

## Prediction
Recorded after the earlier missions, before filling in the table.
All five mechanisms answer the same authorization question ("may this subject do this to this object?"), but they differ in who decides (the owner, the administrator, or a role definition) and in how fine-grained the decision is. I expected DAC and ACLs to be owner-controlled, MAC to be enforced regardless of ownership, RBAC to work through roles rather than individual users, and capabilities to split root's power into smaller pieces.

## Experiment
Comparison built from my own observations:

| Mechanism | Decision basis | Example observed in this project | Limitation |
|---|---|---|---|
| **DAC** (owner/group/other permissions) | The resource owner chooses who gets read/write/execute. | Mission 7: Alice's file was readable by Bob at 644 (`rw-r--r--`); after `chmod 600` Bob got `Permission denied`, and Bob could not `chmod` Alice's file (`Operation not permitted`). | Access depends on the owner's choices and mistakes; any program running as the user inherits all of that user's access; no central policy. |
| **ACLs** | Per-user and per-group entries on a file, still set by the owner, with a mask limiting effective rights. | Mission 8: `setfacl -m u:bob:r` gave Bob read access without changing ownership; `setfacl -m m::---` made it `#effective:---` and Bob was denied again. | Still discretionary; many entries are hard to audit; the mask can silently reduce rights; `ls -l` shows the mask in the group slot. |
| **MAC** (AppArmor) | A system-wide policy written by the administrator and enforced by the kernel regardless of file ownership. | Baseline audit of this VM: AppArmor loaded, 239 profiles, 161 in enforce mode (for example the profile for `/usr/bin/man`). | Needs a profile per program; unconfined programs get no protection; policy is complex to write and maintain. |
| **RBAC** | Permissions are attached to roles; users get permissions by being assigned a role. | Closest thing on this VM: membership of the `sudo` group (my account `dlc` is in `sudo` and `adm`) grants administrator rights. Not full RBAC. | Linux has no complete built-in RBAC; groups are coarse; too many roles become hard to manage. |
| **Capabilities** | Root's power is split into separate privileges granted to a program or process. | Baseline audit: `/usr/bin/ping` has `cap_net_raw=ep`, so it can open raw sockets without being root. | Some capabilities (for example `CAP_SYS_ADMIN`) are so broad they are nearly root; adding capabilities to the wrong binary is dangerous. |

One realistic scenario for each mechanism:

- **DAC:** a student keeps a lab report in their home directory and sets `chmod 600` so classmates cannot read it.
- **ACLs:** Alice owns a project file and wants her teammate Bob, and nobody else, to read it, so she adds a read entry for Bob instead of opening it to a whole group.
- **MAC:** a document viewer that processes untrusted files is compromised. Its AppArmor profile still stops it from reading the user's SSH keys, even though it runs as that user.
- **RBAC:** a hospital grants the role "database administrator" (backup, schema changes, user management). Staff get the role when they take the job and lose it when they change jobs, so no one's individual permissions need editing.
- **Capabilities:** `ping` needs raw network sockets and nothing else. Giving it `cap_net_raw` instead of running it as root means that a bug in `ping` does not hand an attacker root.

## Observation
- DAC and ACLs both answer "who decides?" with "the owner". The difference is how fine-grained the answer can be.
- MAC is the only one here that does not depend on who owns the resource: the same policy applies to every process in the profile.
- Capabilities answer a different question: not "who may open this file?" but "which privileged operations may this process perform?".
- These mechanisms stack. A process can be allowed by DAC, still blocked by AppArmor, and run without most capabilities.

## Concept
**Authorization** decides what an already-authenticated subject may do. DAC, ACLs, MAC, RBAC and capabilities are different ways to express and enforce that decision. Least privilege and defense in depth explain why several of them are used together.

## Defense
- Use restrictive default permissions (DAC) and add ACL entries only for the exact users who need access.
- Confine risky programs with MAC profiles.
- Grant administrator rights through roles or groups, and keep those groups small.
- Prefer a narrow capability over running a program as root, and never add capabilities to system binaries without a reason.

## Verification
The table entries are traceable to evidence from earlier missions: `missions/mission-07/evidence/`, `missions/mission-08/evidence/`, `missions/mission-20/evidence/` and the baseline audit of this VM (AppArmor status and `getcap` output).

## Reflection
No single mechanism is enough. DAC alone trusts every program a user runs. MAC alone does not express "Bob may read this one file". Capabilities and roles reduce how much one compromised account or program can do. The final machine needs them layered.

## Answers to "Think about it"

**Q53. For DAC, who normally controls the access decision?**
The owner of the resource (root can also override).

**Q54. For MAC, who defines the policy?**
The system administrator or security policy author. Ordinary users cannot change it, and the kernel enforces it regardless of file ownership.

**Q55. How would RBAC express a role such as "database administrator"?**
Define a role "database administrator" with its set of permissions (for example backup, schema changes, managing database users), then assign users to that role. Users get the permissions only through the role. On Linux this is approximated with a group and a sudo rule limited to the database commands.

**Q56. What is the security idea behind a capability?**
Split the all-or-nothing power of root into small, separate privileges and grant a program only the one it needs (for example `cap_net_raw` for `ping`). If the program is compromised, the attacker gets only that narrow power. This is least privilege.

**Q57. How do ACLs complement traditional permissions?**
Traditional permissions only have three classes (owner, group, other). ACLs add named user and group entries so one specific user can be granted access without changing ownership or opening the file to everyone.

## Evidence files
- Comparison table and the five scenarios above.
- Supporting evidence: `missions/mission-07/evidence/`, `missions/mission-08/evidence/`, `missions/mission-20/evidence/`, plus the baseline audit output (not committed).
