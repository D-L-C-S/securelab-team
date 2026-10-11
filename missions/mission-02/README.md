# Mission 2: Meet the Kernel

**Owner:** Siddharth  |  **Reviewed by:** Rithvik (pending)  |  **Date:** 2026-10-11
**Environment:** Ubuntu 26.04.1 LTS, x86_64, VirtualBox VM, gcc 15.2.0, strace 6.19, flags: -Wall -Wextra

## Question
Where is the boundary between an application and the kernel, and which system calls cross it when a program creates and writes a file?

## Prediction
openat creates/opens hello.txt, write writes the message, close closes the descriptor. Before main(), startup code (dynamic loader) would also trigger brk, mmap, openat and read to load shared libraries.

## Experiment
    $ gcc -Wall -Wextra src/syscall_demo.c -o ~/securelab/bin/syscall_demo
    $ ~/securelab/bin/syscall_demo ; cat hello.txt
    Hello from user space!
    $ strace -e trace=openat,write,close ~/securelab/bin/syscall_demo
    openat(AT_FDCWD, "hello.txt", O_WRONLY|O_CREAT|O_TRUNC, 0644) = 3
    write(3, "Hello from user space!\n", 23) = 23
    close(3)                                = 0

Full trace: evidence/strace-full.txt. Filtered trace: evidence/strace-filtered.txt.

## Observation
The prediction was correct. The trace starts with execve (kernel loads the program), then the dynamic loader maps libc via openat/read/pread64/mmap/mprotect, then my three calls run, then exit_group. glibc's open() appears as the openat syscall. The file descriptor is 3 because 0, 1, 2 are stdin/stdout/stderr. write returned 23, the exact message length. A failed call shows the kernel refusing: access("/etc/ld.so.preload") = -1 ENOENT.

## Concept
User mode vs kernel mode. Applications cannot touch hardware; they request services through system calls, and the kernel checks permissions (using the process's UID/GID) before acting.

## Defense
Privilege separation via CPU modes and the system call interface: the kernel mediates every access to files and devices.

## Verification
strace shows every file operation going through a syscall that the kernel completed or rejected with an error code.

## Reflection
If applications could access hardware directly, any program could read or overwrite any file or device and bypass all permission checks, and one buggy program could crash or compromise the whole system.

## Diagram: application -> system call -> kernel -> resource
    USER MODE    syscall_demo (UID 1000): open() / write() / close()
                              |  system call (trap into kernel)
    ========================= v ======= privilege boundary
    KERNEL MODE  Linux kernel (TCB): checks permissions, VFS -> ext4 -> disk driver
                              |
                              v
    RESOURCE     disk: hello.txt

## Answers to "Think about it"
4. Observed: execve, brk, mmap, openat, read, pread64, mprotect, close, exit_group, and the key three: openat (open), write, close.
5. Applications should not directly control hardware because it could cause security problems, damage resources, or interfere with other programs. Hardware access needs privileged CPU instructions that only kernel mode may run, so the kernel manages access safely and shares resources fairly.
6. The kernel is part of the TCB because it enforces security and access permissions for the entire system. If the kernel is compromised, an attacker could bypass those protections and gain control of the system.

## Evidence files
- src/syscall_demo.c
- evidence/strace-full.txt, evidence/strace-filtered.txt
