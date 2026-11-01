# Mission 08: Access Control Lists (ACLs)

**Owner:** Ani  
**Reviewed by:** Pending  
**Date:** 2026-11-01  
**Environment:** Ubuntu 26.04.1 LTS, ARM64 (aarch64).

## Question

How do Linux Access Control Lists (ACLs) provide more granular access control than traditional owner, group and other permissions?

## Prediction

A file owned by Alice with permissions `600` should prevent Bob from reading it.

Adding an ACL entry granting Bob read access should allow him to access the file without changing its ownership or granting access to all other users.

Restricting the ACL mask should subsequently remove Bob's effective read permission, even if his individual ACL entry still specifies read access.

## Experiment

### Experiment 1: Initial Permissions

Created a file owned by Alice with permissions `600`:

```bash
sudo -u alice bash -c 'echo "This is Alice confidential data." > /tmp/acl_secret.txt'
sudo chown alice:alice /tmp/acl_secret.txt
sudo chmod 600 /tmp/acl_secret.txt
getfacl /tmp/acl_secret.txt
```

The initial ACL was:

```text
user::rw-
group::---
other::---
```

Bob attempted to read the file and received `Permission denied`.

### Experiment 2: Granting Bob Read Access

Added an ACL entry granting Bob read permission:

```bash
sudo setfacl -m u:bob:r /tmp/acl_secret.txt
getfacl /tmp/acl_secret.txt
```

The updated ACL contained:

```text
user::rw-
user:bob:r--
group::---
mask::r--
other::---
```

Bob successfully read the file.

The output of `ls -l` showed:

```text
-rw-r-----+
```

The `+` symbol indicates that the file has an extended ACL.

### Experiment 3: Restricting Access Using the ACL Mask

Changed the ACL mask:

```bash
sudo setfacl -m m::--- /tmp/acl_secret.txt
getfacl /tmp/acl_secret.txt
```

The updated ACL contained:

```text
user::rw-
user:bob:r--        #effective:---
group::---
mask::---
other::---
```

Although Bob's individual ACL entry still specified read permission, the mask restricted his effective permissions.

Bob's subsequent attempt to read the file returned `Permission denied`.

## Observation

Initially, Bob could not access Alice's file because its permissions were set to `600`.

After adding the ACL entry `user:bob:r--`, Bob successfully read the file without changing its ownership or granting access to all other users.

After changing the ACL mask to `---`, Bob lost his effective read permission, even though his individual ACL entry remained unchanged.

This demonstrated how ACL entries and the ACL mask work together to determine effective permissions.

## Concept

**Access Control Lists (ACLs):** ACLs extend traditional Linux permissions by allowing permissions to be assigned to specific users and groups.

**ACL Mask:** The mask defines the maximum effective permissions for named users, the owning group and named groups. It does not restrict the file owner's `user::` entry or the `other::` entry.

**Effective Permissions:** For entries affected by the mask, effective permissions are calculated by intersecting the permissions in the individual ACL entry with the mask.

For example:

- Bob's ACL entry: `r--`
- ACL mask: `---`
- Effective permissions: `---`

Thus, Bob's individual entry grants read permission, but the mask prevents him from exercising it.

## Defense

ACLs provide fine-grained access control when traditional owner/group/other permissions are insufficient.

Security controls include:

- Granting only the minimum required permissions to individual users.
- Using restrictive ACL masks to limit effective permissions.
- Regularly inspecting ACL configurations using `getfacl`.
- Removing unnecessary ACL entries using `setfacl`.
- Avoiding overly permissive access configurations.

## Verification

The experiment demonstrated three different access states:

| State | Bob's ACL entry | ACL mask | Bob's effective access |
|---|---|---|---|
| Initial permissions | Not present | Not applicable | Denied |
| ACL added | `r--` | `r--` | Read allowed |
| Mask restricted | `r--` | `---` | Denied |

The experiment verified that ACLs can grant specific users access independently of traditional ownership categories, while the ACL mask can restrict their effective permissions.

## Reflection

Without properly configured ACLs, users may receive more permissions than necessary or be unintentionally denied access.

ACLs provide more precise access control, but incorrect entries or masks can still introduce security weaknesses.

Regular ACL inspection and the principle of least privilege help maintain secure access configurations.

## Answers to "Think about it"

**Q22. What changed when the ACL was added?**

Initially, the file had permissions `600`, meaning only Alice, the owner, could read and write it. Bob received a Permission denied error when attempting to access it.

After executing:

```bash
sudo setfacl -m u:bob:r /tmp/acl_secret.txt
```

Bob received an additional ACL entry:

```text
user:bob:r--
```

This granted Bob read access without changing the file's ownership or traditional owner/group/other permissions. Bob could subsequently read Alice's file.

**Q23. Why is an ACL useful when owner/group/other is insufficient?**

Traditional Linux permissions provide access control through three categories: owner, group and others.

However, they cannot conveniently grant different permissions to multiple individual users without modifying group membership or granting broader access.

ACLs provide finer-grained access control by allowing specific permissions to be assigned to individual users and groups.

For example, Alice could grant Bob read access to her file while keeping other users completely restricted.

**Q24. What security principle is being exercised?**

The experiment demonstrates the Principle of Least Privilege.

This principle states that users should receive only the minimum permissions necessary to perform their tasks.

Alice granted Bob read-only access rather than giving him write access or changing the file's ownership. The ACL mask further demonstrated how effective permissions can be restricted.

## Evidence files

The following evidence should be placed in the `evidence/` subfolder:

- `acl-initial.png` – Initial ACL showing that Bob has no access.
- `acl-bob-access.png` – Updated ACL showing Bob's read permission and successful file access.
- `acl-mask-restricted.png` – ACL showing Bob's individual read entry but no effective permission due to the restricted mask.


