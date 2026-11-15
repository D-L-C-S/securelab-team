# Mission 12: The Secret File (File Ownership & Permissions)

**Owner:** Anvesh  |  **Reviewed by:** Ani  |  **Date:** 2026-11-15
**Environment:** Ubuntu 26.04.1 LTS, amd64 (x86_64)

## Question
How can file ownership, groups and permission bits restrict a confidential file to only the right users, and does a directory hierarchy enforce that in practice?

## Prediction
I expect alice, who is in the securelab group, to be able to read /opt/securelab/secrets/incident.txt and list the secrets directory, because the directory is 750 and the file 640 owned by group securelab. I expect bob, who is not in the securelab group, to be denied both reading the file and listing the directory. The public directory (755) should be reachable by everyone, while employees and secrets (750) should be restricted to root and the securelab group.

## Experiment
A directory hierarchy owned by `root:securelab`, with `alice` added to the `securelab` group and `bob` left out.

### Permission design
| Path | Owner:Group | Mode | Octal | Who can reach it | Purpose |
|---|---|---|---|---|---|
| `/opt/securelab` | root:securelab | `drwxr-xr-x` | 755 | everyone (traverse/list) | shared root, must be reachable by all |
| `/opt/securelab/public` | root:securelab | `drwxr-xr-x` | 755 | everyone | open, public area |
| `/opt/securelab/employees` | root:securelab | `drwxr-x---` | 750 | root + securelab group | staff-only |
| `/opt/securelab/secrets` | root:securelab | `drwxr-x---` | 750 | root + securelab group | sensitive, team-only |
| `/opt/securelab/secrets/incident.txt` | root:securelab | `-rw-r-----` | 640 | root rw, securelab read, others none | confidential, read-only to the team |

### Actual permissions (ls -ld / ls -l)
```
drwxr-xr-x root securelab /opt/securelab           (755)
drwxr-xr-x root securelab /opt/securelab/public    (755)
drwxr-x--- root securelab /opt/securelab/employees (750)
drwxr-x--- root securelab /opt/securelab/secrets   (750)
-rw-r----- root securelab /opt/securelab/secrets/incident.txt (640)
```

### Group membership
```
alice: uid=1001(alice) ... groups=1001(alice),1003(securelab)   <- in securelab
bob:   uid=1002(bob)  ... groups=1002(bob)                      <- NOT in securelab
```

### Access tests
```
# alice (in securelab) reads the secret:
$ sudo -u alice cat /opt/securelab/secrets/incident.txt
CONFIDENTIAL: incident #2026-11 details          <- ALLOWED

# bob (not in securelab) reads the secret:
$ sudo -u bob cat /opt/securelab/secrets/incident.txt
cat: /opt/securelab/secrets/incident.txt: Permission denied   <- DENIED

# alice lists the secrets directory:
$ sudo -u alice ls /opt/securelab/secrets
incident.txt                                     <- ALLOWED

# bob lists the secrets directory:
$ sudo -u bob ls /opt/securelab/secrets
ls: cannot open directory '/opt/securelab/secrets': Permission denied   <- DENIED
```
## Observation
The group model worked exactly as designed. alice, a member of `securelab`, could both read `incident.txt` and list the `secrets` directory. bob, who is not in the group, was denied both. A separate detail confirmed the model: my own account (anvesh), although a sudoer, could not even run `ls -l` on `incident.txt` without sudo, because anvesh is not in `securelab` and the `secrets` directory is 750. Access depends on group membership, not on being an admin.

## Concept
This is **discretionary access control through ownership, groups and permission bits**, applied as **least privilege**. Each object is owned by `root:securelab`, and the permission bits grant read/list only to the group that needs it. The confidential file is 640 (team-readable, world-denied) inside a 750 directory (team-reachable, world-blocked), so two layers, directory and file, must both allow access before a user gets in.

## Defense (why the design holds)
- **Directory 750 on secrets/employees** removes the execute (search) bit for "other", so non-members cannot traverse into the directory at all, which is what blocks bob before file permissions even matter.
- **File 640 on incident.txt** gives the owning group read-only access and "other" nothing, keeping the contents confidential to the team.
- **Group ownership `root:securelab`** means membership, not admin status, decides access, so adding or removing a person from the group is the single control point.

## Verification
Both the allowed and denied states shown above with real accounts:
- alice (group member): read succeeds, directory listing succeeds.
- bob (non-member): read denied, directory listing denied.
The contrast between alice's success and bob's "Permission denied" on the identical commands is direct proof the permissions enforce the policy.

## Reflection
If the secrets directory or incident.txt were made world-readable (e.g. 755 / 644), bob and every other account on the machine, including any compromised low-privilege service, could read confidential incident data. The 750/640 design keeps the blast radius of a nosy or compromised ordinary account to nothing, because they cannot even traverse into the directory. Least privilege here means only the security team (root plus the securelab group) can reach the file, and everyone else is stopped by the directory bit before the file is ever consulted.
## Answers to "Think about it"

**35. Why does directory permission matter as well as file permission?**
To reach a file you must be able to traverse (execute bit) and, to see names, read the directory that contains it. Even if a file's own bits would allow access, a directory without search permission blocks you from reaching the file at all; and a too-open directory can leak filenames or allow renaming/deletion regardless of the file's bits. Here the 750 on `secrets` is what stops bob before `incident.txt`'s own permissions are ever checked.

**36. Who should read the incident file?**
Only root and members of the `securelab` group (here, alice). The file is 640 inside a 750 directory, so confidential incident data is limited to the security team, which is exactly who needs it, following least privilege.

**37. What would happen if the file were world-readable?**
Any user on the system, including bob and any compromised unprivileged account, could read the confidential incident details. That breaks confidentiality and least privilege, exposing sensitive data far beyond the team responsible for it.

## Evidence files
- `01-permissions.txt` — `ls -ld` of the hierarchy and `ls -l` of incident.txt (modes 755/750/640).
- `02-alice-id.txt` — alice's group membership (includes securelab).
- `03-bob-id.txt` — bob's group membership (no securelab).
- `04-access-tests.txt` — alice allowed, bob denied, for both reading the file and listing the directory.
