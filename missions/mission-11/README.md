# Mission 11: Why Didn't the Attack Work? (Memory Defenses)

**Owner:** Anvesh  |  **Reviewed by:** Ani  |  **Date:** 2026-11-15
**Environment:** Ubuntu 26.04.1 LTS, amd64 (x86_64), gcc 15.2.0

## Question
What memory-protection mechanisms does the compiler and OS apply to a program, and how do a protected build and a deliberately unprotected build differ?

## Prediction
I expect checksec to report the protected build with a stack canary, NX enabled and PIE enabled, while the unprotected build (compiled with -fno-stack-protector -no-pie -z execstack) shows no canary, NX disabled and no PIE. I expect the ASLR value to be 2 (full randomization). Running both with an input longer than 16 bytes, I expect the protected build to be stopped by the stack canary, while the unprotected build has no canary to catch the overflow, so it either finishes with corrupted memory or crashes outright.

## Experiment
Two builds of the same program: one with default protections, one with selected protections disabled for observation only.
```
$ gcc -Wall -Wextra -O0 -fstack-protector-strong -fPIE -pie src/memory_overflow_demo.c -o ~/securelab/bin/memory_protected
$ gcc -Wall -Wextra -O0 -fno-stack-protector -no-pie -z execstack src/memory_overflow_demo.c -o ~/securelab/bin/memory_unprotected
```

### checksec (protected vs unprotected)
```
PROTECTED:
RELRO           STACK CANARY      NX            PIE             RPATH      RUNPATH      Symbols     FORTIFY
Full RELRO      Canary found      NX enabled    PIE enabled     No RPATH   No RUNPATH   40 Symbols  No

UNPROTECTED:
RELRO           STACK CANARY      NX            PIE             RPATH      RUNPATH      Symbols     FORTIFY
Partial RELRO   No canary found   NX disabled   No PIE          No RPATH   No RUNPATH   37 Symbols  No
```

### ASLR value
```
$ cat /proc/sys/kernel/randomize_va_space
2
```
(2 = full randomization, the default.)

### NX / executable stack (readelf GNU_STACK)
```
protected:    GNU_STACK ... RW     (stack is read/write, NOT executable -> NX on)
unprotected:  GNU_STACK ... RWE    (stack is read/write/EXECUTE -> NX off)
```

### Behaviour with a 34-byte input into the 16-byte buffer
```
$ ~/securelab/bin/memory_protected THIS_INPUT_IS_LONGER_THAN_SIXTEEN
*** stack smashing detected ***: terminated
exit: 134

$ ~/securelab/bin/memory_unprotected THIS_INPUT_IS_LONGER_THAN_SIXTEEN
Copying 34 bytes into a 16-byte buffer...
Program reached the end of the copy.
buffer now holds: THIS_INPUT_IS_LONGER_THAN_SIXTEEN
exit: 0
```
## Observation
checksec confirmed the protected build carries Full RELRO, a stack canary, NX enabled and PIE enabled; the unprotected build has only Partial RELRO, no canary, NX disabled and no PIE. readelf agreed: the protected stack is `RW` while the unprotected stack is `RWE` (executable). System ASLR is set to 2. The decisive difference appeared at run time with the same 34-byte overflow: the protected build was caught by the canary and aborted (exit 134), while the unprotected build had no canary to notice the corruption and ran to the end reporting success (exit 0), even though it had just overwritten memory past the buffer.

## Concept
These are **modern memory defenses** layered as **defense in depth**. A **stack canary** detects overflows that reach the return address. **NX/DEP** marks writable memory non-executable so injected data cannot run as code. **ASLR** randomizes where code, libraries and the stack load, and **PIE** extends that randomization to the main executable itself. **RELRO** write-protects relocation data (the GOT) so it cannot be overwritten to hijack control flow. No single one is complete; together they cover different attack steps.

## Defense (each mechanism linked to a threat)
- **Stack canary** -> stack buffer overflow aimed at the saved return address. If the overflow crosses the guard, the mismatch is caught and the process aborts before returning.
- **NX / DEP** -> code injection. Shellcode written into a writable region (stack/heap) cannot execute, because those pages are not executable.
- **ASLR** -> attacks that rely on known addresses (return-to-libc, ROP). Randomized base addresses mean the attacker cannot predict where code or data lives without an information leak.
- **PIE** -> extends ASLR to the program's own code, so even the main binary's functions are at unpredictable addresses.
- **RELRO** -> GOT-overwrite attacks. Making relocation tables read-only after startup stops an attacker redirecting a library call to their own code.

## Verification
Same source, same overflow, two builds, protections untouched at the system level:
- Protected build: the canary fired and the program was aborted (exit 134). The attack path was closed loudly and safely.
- Unprotected build: with no canary the identical overflow went undetected and the program reported success (exit 0), demonstrating that without the guard the corruption is silent. A larger overflow in this build instead produces an uncontrolled segmentation fault, the uncontrolled state in which real exploitation happens.
The difference between "stack smashing detected / abort" and "silent exit 0" is direct proof that the canary is the mechanism doing the detecting.
## Reflection
If only one defense were present it could be defeated: a canary can be bypassed with an information leak or a targeted overwrite, ASLR falls to an address leak, NX is sidestepped by reuse attacks (ROP/ret2libc). Because each defense covers a different step of an attack, layering them forces an attacker to defeat all of them at once. In this experiment the canary alone stopped the overflow, but had it failed, NX would still block injected shellcode and ASLR/PIE would hide the addresses an attacker needs, which is exactly why defense in depth is stronger than any single control.

## Answers to "Think about it"

**31. What does ASLR make harder to predict?**
The memory addresses where the program's code, shared libraries, stack and heap are placed. ASLR randomizes these base addresses on each run, so an attacker cannot rely on hard-coded locations for a payload or a jump target without first leaking an address.

**32. What does NX prevent a writable memory region from being used for?**
Executing code. NX/DEP marks writable regions such as the stack and heap as non-executable, so data an attacker writes there (shellcode) cannot be run as instructions.

**33. What does a stack canary attempt to detect?**
A stack buffer overflow that has overwritten the saved return address. A secret guard value sits between the local buffers and the return address; if an overflow changes it, the mismatch is detected just before the function returns and the program is aborted.

**34. Why is defense in depth better than relying on one protection?**
Because every single protection can be bypassed under the right conditions, and each one only covers part of an attack. Layering independent defenses means an attacker must defeat all of them simultaneously, and if one fails the others still hold. Here the canary caught the overflow, but even if it had not, NX would block injected code and ASLR/PIE would conceal the addresses needed to exploit it.

## Evidence files
- `src/memory_overflow_demo.c` — the program built two ways (compiled binaries are not committed).
- `01-checksec-protected.txt` — checksec: Full RELRO, canary, NX, PIE all present.
- `02-checksec-unprotected.txt` — checksec: Partial RELRO, no canary, NX off, no PIE.
- `03-aslr.txt` — system ASLR value (2 = full randomization).
- `04-nx-protected.txt` — GNU_STACK `RW` (non-executable stack).
- `05-nx-unprotected.txt` — GNU_STACK `RWE` (executable stack).
- `06-run-protected.txt` — overflow stopped by the stack canary (exit 134).
- `07-run-unprotected.txt` — same overflow undetected, program exits 0 (no canary).
