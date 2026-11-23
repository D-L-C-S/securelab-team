# Mission 4: Can One Process Read Another?

**Owner:** Siddharth  |  **Reviewed by:** Rithvik (pending)  |  **Date:** 2026-10-11
**Environment:** Ubuntu 26.04.1 LTS, x86_64, VirtualBox VM, gcc 15.2.0, flags: -Wall -Wextra

## Question
What does a process's virtual address space look like, and why is a pointer from one process not usable by another?

## Prediction
`&secret` (a local variable) falls in [stack]. With ASLR the address changes between runs. Other regions: [heap], shared libraries (libc), code and data of the program.

## Experiment
    $ ~/securelab/bin/address_space > evidence/run1.txt & sleep 1; cat /proc/$!/maps
    (run twice, saved maps and printouts in evidence/)
    $ cat /proc/sys/kernel/randomize_va_space
    2

| | Run 1 | Run 2 |
|---|---|---|
| PID | 5963 | 5996 |
| &secret | 0x7ffd8cbe09f4 | 0x7ffd025f9a14 |
| [stack] range | 7ffd8cbc1000-7ffd8cbe2000 | 7ffd025da000-7ffd025fb000 |

## Observation
Both predictions were correct: &secret lies inside [stack] in each run, and the address differs between runs (ASLR value 2 = full randomization). Both runs hold the same value, 12345, at different virtual addresses. The maps also show the program's own segments (r--p, r-xp code, r--p, rw-p data), [heap], libc.so.6 and ld-linux segments, [vdso]/[vvar], and [stack]. Code is r-x (not writable); writable data is rw- (not executable). Note: output redirected to a file was fully buffered, so the printout only appeared after the program exited.

## Concept
Virtual memory: each process has its own virtual address space, translated to physical memory by the MMU using per-process page tables set up by the kernel. Isolation follows from separate page tables plus permission bits.

## Defense
MMU-enforced address-space isolation and page permissions (r/w/x), plus ASLR making addresses unpredictable.

## Verification
maps-run1/run2 show the stack range containing &secret and the randomized addresses; aslr-value.txt shows 2.

## Reflection
Without isolation any process could read or overwrite another's memory (keys, passwords), and one bug could corrupt the whole system.

## Labelled address-space diagram (high to low addresses)
    0xffffffffff600000  [vsyscall]
    0x7ffd...           [stack]     rw-   local variables (secret), grows down
    0x76e7...           [vdso]/[vvar]  kernel-provided pages
    0x76e7...           ld-linux (dynamic loader)
    0x76e7...           libc.so.6   r-- / r-x / rw-   shared library
    0x5a86...           [heap]      rw-   malloc, grows up
    0x5a86...           program: rw- data, r-x code, r-- read-only
    0x0000...           (unmapped)

## Answers to "Think about it"
10. A process's address space contains its code, global and static data, heap, stack and memory-mapped regions such as shared libraries. These hold the instructions and data the process needs to run.
11. Each process has its own virtual address space and page tables, so the pointer is meaningful only within the original process. In another process the same virtual address maps to different physical memory or to nothing (a segmentation fault), and the OS does not allow access to another process's memory.
12. The MMU translates virtual to physical addresses using page tables set up by the kernel and enforces the read/write/execute permissions on every access, preventing processes from reading, writing or executing memory they are not authorized to.

## Short explanation of isolation
Isolation comes from separate page tables per process, enforced by the MMU, with the kernel in control of the mappings.

## Evidence files
- src/address_space.c
- evidence/run1.txt, run2.txt, maps-run1.txt, maps-run2.txt, aslr-value.txt
