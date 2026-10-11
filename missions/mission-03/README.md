# Mission 3: Process Detective

**Owner:** Siddharth  |  **Reviewed by:** Rithvik (pending)  |  **Date:** 2026-10-11
**Environment:** Ubuntu 26.04.1 LTS, x86_64, VirtualBox VM, bash

## Question
What security-relevant metadata does Linux expose about a running process, and how can I build a small inspector from /proc?

## Prediction
For a `sleep 600` process: 1 thread, Uid line with four identical values equal to my UID (1000), and 3 open file descriptors (stdin, stdout, stderr).

## Experiment
    $ sleep 600 &
    $ src/proc_inspector.sh 5750

Script: src/proc_inspector.sh (extended with start time, executable path and a descriptor listing). Output saved in evidence/proc_inspector_output.txt.

## Observation
All predictions were correct.

    PID: 5750
    Command: sleep 600
    State:  S (sleeping)    PPid: 4301
    Uid:    1000 1000 1000 1000    Gid: 1000 1000 1000 1000
    VmSize: 17652 kB    VmRSS: 8268 kB    Threads: 1
    Open file descriptors: 3
    Started: Sun Oct 11 15:19:04 2026
    Executable: /usr/lib/cargo/bin/coreutils/sleep
    fd 0, 1, 2 -> /dev/pts/1 (the SSH session's pseudo-terminal)

Notes: VmSize is virtual address space, VmRSS is memory resident in RAM. On Ubuntu 26.04 sleep is the Rust uutils implementation, which the executable path reveals. stdin/stdout/stderr all point to the same terminal device.

## Concept
Processes are described by PID, PPID, credentials (real/effective/saved/filesystem UID and GID), state, threads, memory use and open files. The kernel exposes all of this through the /proc pseudo-filesystem.

## Defense
Monitoring and visibility: inspecting /proc lets an investigator spot processes with unexpected privileges, parents, executable paths, resource use or open files.

## Verification
The inspector output matched the predictions and the system's ps output for the same process.

## Reflection
Without per-process metadata an investigator could not tell what a suspicious process is, who owns it, what it has open, or how much it consumes.

## Answers to "Think about it"
7. /proc/<PID>/status reveals the process's user and group IDs, parent process ID, state, number of threads and memory usage. This helps identify suspicious processes and understand their privileges and resource usage.
8. A process that consumes too much CPU, memory or other resources can slow down or crash the system, so resource exhaustion attacks availability and can be used for denial of service (DoS).
9. The number of threads helps identify unusual behaviour, such as an unexpectedly large number of threads, which may indicate resource exhaustion or suspicious activity. Threads also share one address space, which matters for concurrency bugs and race conditions.

## How /proc helps investigation
/proc exposes live kernel data per process (cmdline, status, fd, exe, maps), so an investigator can see what is running, as whom, from where, and what it has open, without special tools.

## Evidence files
- src/proc_inspector.sh
- evidence/proc_inspector_output.txt
