# Mission 07: Discretionary Access Control (DAC)

**Owner:** Ani  
**Reviewed by:** Pending  
**Date:** 2026-11-01  
**Environment:** Ubuntu 26.04.1 LTS, ARM64 (aarch64).

## Question

How does Linux Discretionary Access Control (DAC) regulate access to files using ownership and permission settings?

## Prediction

A file owned by Alice with permissions `644` should allow Bob to read it because the permissions grant read access to other users.

After changing the permissions to `600`, Bob should no longer be able to read the file because only the owner retains read and write permissions.

## Experiment

### Experiment 1: Creating Users and File

Created two Linux users:

- Alice (UID: 1001)
- Bob (UID: 1002)

Created a file owned by Alice:

```bash
sudo -u alice bash -c 'echo "This is Alice confidential data." > /tmp/alice_secret.txt'
sudo chown alice:alice /tmp/alice_secret.txt
ls -l /tmp/alice_secret.txt
```

### Experiment 2: Default Permissions (644)

The file initially had the following permissions:

```text
-rw-r--r--
```

Bob attempted to read the file:

```bash
sudo -u bob cat /tmp/alice_secret.txt
```

**Observation:** Bob successfully read the file because the permissions granted read access to others.

### Experiment 3: Restricting Permissions (600)

Changed the file permissions:

```bash
sudo chmod 600 /tmp/alice_secret.txt
ls -l /tmp/alice_secret.txt
```

The updated permissions were:

```text
-rw-------
```

Bob attempted to read the file again:

```bash
sudo -u bob cat /tmp/alice_secret.txt
```

**Observed result:**

```text
cat: /tmp/alice_secret.txt: Permission denied
```

## Observation

Initially, Bob could read Alice's file because the permissions were set to `644` (`rw-r--r--`).

After changing the permissions to `600` (`rw-------`), Bob was denied access.

This demonstrates how Linux file permissions control access based on the file owner, owning group and other users.

## Concept

**Discretionary Access Control (DAC):** A security model in which the owner of a resource can determine which users are allowed to access it.

Linux traditionally represents file permissions through three categories:

- **Owner:** The user who owns the file.
- **Group:** Users belonging to the file's assigned group.
- **Others:** All users who are neither the file owner nor members of its owning group.

Permission values:

| Permission | Symbol | Numeric value |
|---|---|---:|
| Read | r | 4 |
| Write | w | 2 |
| Execute | x | 1 |
| None | - | 0 |

For example:

- `644` = Owner: read/write, Group: read, Others: read.
- `600` = Owner: read/write, Group: no permissions, Others: no permissions.

## Defense

Restrictive file permissions help prevent unauthorized access to sensitive information.

The `chmod` command can modify file permissions, while `chown` can change file ownership.

For confidential files, permissions such as `600` ensure that only the owner has read and write access.

Administrators should regularly review file ownership and permissions to prevent unintended information exposure.

## Verification

The experiment demonstrated the difference between permissive and restrictive file permissions.

| Permission | Alice | Bob | Result |
|---|---|---|---|
| 644 | Read and write | Read | Bob successfully accessed the file |
| 600 | Read and write | No access | Bob received Permission denied |

This verified that changing the discretionary permissions successfully restricted access.

## Reflection

Incorrectly configured permissions can expose sensitive information to unauthorized users.

Applying the principle of least privilege through restrictive permissions helps ensure that users receive only the access they require.

## Answers to "Think about it"

**Q19. Why did Bob's access change after chmod 600?**

Initially, the file had permissions `644` (`rw-r--r--`). This allowed the owner to read and write, while the group and other users could read the file. Therefore, Bob could access Alice's file.

After executing `chmod 600`, the permissions changed to `rw-------`. This removed all permissions for the group and other users, leaving only Alice with read and write access.

Consequently, Bob received a Permission denied error when attempting to access the file.

**Q20. Who controls the discretionary permission on this file?**

The file owner, Alice, controls the discretionary permissions on the file. She can decide which permissions are granted to the owner, group and other users.

A privileged administrator (root) can also modify ownership and permissions.

**Q21. How does this experiment demonstrate least privilege?**

The Principle of Least Privilege states that users should receive only the minimum permissions necessary to perform their tasks.

By changing the file permissions from `644` to `600`, Alice restricted access to herself and prevented Bob and other users from unnecessarily accessing the confidential file.

This demonstrates how restrictive permissions help protect sensitive information from unauthorized access.

## Evidence files

The following evidence should be placed in the `evidence/` subfolder:

- `dac-permissions-644.png` – File ownership and permissions showing `644`, with Bob successfully reading the file.
- `dac-permissions-600.png` – Updated permissions showing `600`, with Bob receiving Permission denied.


