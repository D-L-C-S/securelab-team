# Mission 1: Who Are You?

**Owner:** Siddharth  |  **Reviewed by:** Rithvik (pending)  |  **Date:** 2026-10-11
**Environment:** Ubuntu 26.04.1 LTS, x86_64, VirtualBox VM, gcc 15.2.0, flags: -Wall -Wextra

## Question
How does Linux associate identity (UID/GID) with users and processes, and what changes when a process runs as root?

## Prediction
Normal run: real and effective UID/GID all 1000 (my user dlc). Run with sudo: all 0 (root).

## Experiment
Commands: id, sudo id, then compiled and ran src/identity.c normally and with sudo.

    $ gcc -Wall -Wextra src/identity.c -o ~/securelab/bin/identity
    $ ~/securelab/bin/identity
    Real UID      : 1000
    Effective UID : 1000
    Real GID      : 1000
    Effective GID : 1000
    $ sudo ~/securelab/bin/identity
    Real UID      : 0
    Effective UID : 0
    Real GID      : 0
    Effective GID : 0

Raw output saved in evidence/ (id-normal.txt, id-sudo.txt, identity-normal.txt, identity-sudo.txt).

## Observation
The prediction was correct. id shows uid=1000(dlc) with extra groups (adm, sudo, lxd, ...); under sudo, id shows uid=0(root) gid=0(root) groups=0(root), so the extra groups are not carried over. Real and effective IDs matched in both runs because the program was started directly as that identity.

## Concept
Every process carries credentials (UID, EUID, GID, EGID). The kernel uses these numbers, not usernames, for permission checks. UID 0 is privileged. sudo starts the command as a different identity (root).

## Defense
Separation of identities plus authentication (sudo password) and authorization (sudo group membership, file permissions).

## Verification
Compared id and the identity program output as a normal user and as root.

## Reflection
Without per-process identities and privilege checks, any program could read or change any file, so one compromised program would compromise the whole machine.

## Answers to "Think about it"
1. UID identifies the user who started a process, while EUID determines the permissions the process uses when accessing resources. They differ for setuid programs.
2. Authentication verifies who a user is (e.g. password login); authorization determines what that user is allowed to access or do (e.g. file permissions).
3. Confidentiality is violated, because sensitive information is accessed by someone who is not authorized to see it.

## Two attack surfaces of a normal workstation
- Network interfaces: attackers may exploit vulnerable services or open ports.
- USB devices: malicious drives can introduce malware or exploit vulnerabilities.

## Evidence files
- evidence/id-normal.txt, evidence/id-sudo.txt: output of id as dlc and as root
- evidence/identity-normal.txt, evidence/identity-sudo.txt: output of identity.c
- src/identity.c: the program
