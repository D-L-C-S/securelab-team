# Mission 10: The Dangerous Array (Buffer Overflow)

**Owner:** Anvesh  |  **Reviewed by:** Ani  |  **Date:** 2026-11-15
**Environment:** Ubuntu 26.04.1 LTS, amd64 (x86_64), gcc 15.2.0, flags: -Wall -Wextra -O0 -g

## Question
What happens when a program copies more data into a fixed-size stack buffer than it can hold, and what stops it?

## Prediction
I expect the program to compile cleanly, because the copy size is only known at run time so the compiler cannot see the overflow. With a short input (under 16 bytes) it should run normally and print both messages. With an input longer than 16 bytes the memcpy will write past the buffer and overwrite the stack canary, so the stack-smashing protector should abort the program before it returns, stopping it with an error instead of finishing normally.

## Experiment
Source: `src/memory_overflow_demo.c` — a 16-byte stack buffer and an unchecked `memcpy` whose length comes from the command-line argument.

### Compile (binary written outside the repo, to ~/securelab/bin)
```
$ gcc -Wall -Wextra -O0 -g src/memory_overflow_demo.c -o ~/securelab/bin/memory_overflow_demo
compiler exit code: 0
```
Clean compile, no warnings: the copy length is only known at run time, so the compiler cannot statically see the overflow.

### Run 1 — short input (fits in 16 bytes)
```
$ ~/securelab/bin/memory_overflow_demo short
Copying 6 bytes into a 16-byte buffer...
Program reached the end of the copy.
buffer now holds: short
exit: 0
```

### Run 2 — long input (34 bytes into a 16-byte buffer)
```
$ ~/securelab/bin/memory_overflow_demo THIS_INPUT_IS_LONGER_THAN_SIXTEEN
*** stack smashing detected ***: terminated
exit: 134
```
## Observation
The short input finished normally (exit 0) and printed all three messages. The long input copied 34 bytes into the 16-byte buffer, overran it, and was killed by `*** stack smashing detected ***` with exit code 134 (128 + signal 6, SIGABRT). The program's own `printf` output did not appear on the long run because stdout was piped and therefore block-buffered: the abort happened before the buffer was flushed, which is itself evidence that `main` never returned normally. The overflow overwrote the stack beyond `buffer[15]`, and the guard detected it.

## Concept
This is a classic **stack buffer overflow** caused by **missing bounds checking**. A fixed-size buffer (`buffer[16]`) sits on the stack, and `memcpy` copies as many bytes as the input length says, with no check that they fit. Writing past the end is **undefined behavior**: the extra bytes land in adjacent stack memory that holds the stack canary, the saved frame pointer, and the saved return address.

## Defense
The relevant protection is the **stack canary** (gcc's `-fstack-protector-strong`, on by default in Ubuntu). The compiler places a secret guard value between local buffers and the saved return address. Before a function returns, it checks the canary; if a buffer overflow has overwritten it, the check fails and the process is aborted instead of being allowed to return to a possibly attacker-controlled address. The deeper fix is **bounds-checked copying** (a size-limited copy such as `snprintf` / `strlcpy` / a `memcpy` with a verified length) so the overflow never happens at all.

## Verification
Both states shown above with the same binary, protection left enabled:
- Insecure path exercised, safe outcome: a short input stays within the buffer and the program completes normally (exit 0).
- Insecure path exercised, overflow outcome: a long input overruns the buffer; the canary check fails and the program is aborted (exit 134) before `main` can return. The difference between exit 0 and the stack-smashing abort is the proof the protection fired exactly when the write crossed the buffer boundary.

```
Stack frame of main(), higher addresses at the bottom:

  +----------------------+  <- buffer[0]   (low address)
  |   buffer[16]         |  16 bytes RESERVED for the copy
  +----------------------+  <- buffer[15]  INTENDED BOUNDARY
  |   ... padding ...    |
  +----------------------+
  |   stack canary       |  secret guard value
  +----------------------+
  |   saved RBP          |
  +----------------------+
  |   saved return addr  |
  +----------------------+  (high address)

SHORT input "short" (6 bytes incl. NUL):
  [ s h o r t \0 _ _ _ _ _ _ _ _ _ _ ]   stays inside buffer  -> OK, exit 0

LONG input "THIS_INPUT_IS_LONGER_THAN_SIXTEEN" (34 bytes incl. NUL):
  buffer (16):  [ T H I S _ I N P U T _ I S _ L O ]
  overflow  >>> N G E R _ T H A N _ S I X T E E N \0
                      ^ overwrites padding, CANARY, saved RBP, return address
  On return the canary check fails -> "*** stack smashing detected ***" -> abort (exit 134)
```

## Reflection
If the stack canary were missing (and no other memory defense applied), the overflow would silently overwrite the saved return address, and `main` would "return" to whatever address those bytes formed. With attacker-controlled input that redirected address could point at injected or existing code, turning a simple copy bug into arbitrary code execution; at best it is an unpredictable crash. The canary converts a silent, exploitable corruption into a loud, safe abort, but it is a last line of defense: the real cure is to never write past the buffer in the first place.

## Answers to "Think about it"

**28. What does it mean to write beyond the end of a buffer?**
It means storing data past the last byte the buffer reserves, into neighbouring memory that was never allocated for it. Here `buffer` reserves 16 bytes, but copying 34 bytes writes 18 extra bytes into the adjacent stack region that holds the canary, the saved frame pointer and the saved return address.

**29. Why is memory corruption a security problem?**
Because the overwritten bytes can include control data such as the saved return address or function pointers. An attacker who controls the input can overwrite that address to redirect execution to code of their choice, turning a memory bug into code execution or at least a crash (denial of service). Even with no attacker, the corrupted state produces undefined, unreliable behaviour.

**30. Why is a bounds-checked operation safer?**
A bounds-checked copy never writes more than the destination can hold; it truncates or reports an error instead of spilling into neighbouring memory. The corruption is prevented at its source rather than relying on a downstream tripwire like the canary, so the return address, frame pointer and other data are never put at risk.

## Evidence files
- `src/memory_overflow_demo.c` — the intentionally unsafe demo program (committed; the compiled binary is not).
- `01-compile.txt` — compiler output: clean build, exit 0 (no static warning for the runtime-sized copy).
- `02-run-short.txt` — short input: normal completion, exit 0.
- `03-run-long.txt` — long input: `*** stack smashing detected ***`, exit 134 (SIGABRT), stopped by the stack canary.
