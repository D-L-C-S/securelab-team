# Mission 06: Inter-Process Communication (IPC)

**Owner:** Ani  
**Reviewed by:** Pending  
**Date:** 2026-11-01  
**Environment:** Ubuntu 26.04.1 LTS, ARM64 (aarch64), GCC 15.2.0. Compiled using `-Wall -Wextra` for pipes and `-Wall -Wextra -pthread` for shared memory.

## Question

How do processes communicate using pipes and shared memory, and what security considerations are involved in protecting IPC mechanisms?

## Prediction

A pipe should allow a parent process to send data to a child process through a kernel-managed communication channel.

Shared memory should allow two processes to access the same memory region directly. However, synchronization should be necessary to coordinate access and prevent inconsistent data.

Both mechanisms should require appropriate access controls to prevent unauthorized processes from accessing communication channels or shared data.

## Experiment

### Experiment 1: Pipe-Based Communication

Implemented a C program using the `pipe()` system call and `fork()` to establish communication between a parent and child process.

The parent writes a message into the pipe, and the child reads it.

Compilation:

```bash
gcc -Wall -Wextra src/pipe_ipc.c -o ~/SECURELAB/bin/pipe_ipc
```

Execution:

```bash
~/SECURELAB/bin/pipe_ipc
```

**Observed output:**

```text
Child received: Hello from the parent
```

System-call verification:

```bash
strace -f -e trace=pipe,pipe2,fork,clone,read,write,close,wait4 ~/SECURELAB/bin/pipe_ipc
```

The trace showed:
- `pipe2()` creating the pipe.
- `clone()` creating the child process.
- `write()` transferring data from the parent.
- `read()` receiving data in the child.
- `close()` closing unused pipe descriptors.
- `wait4()` allowing the parent to wait for the child.

### Experiment 2: Shared Memory Communication

Implemented a second C program using POSIX shared memory.

The implementation used:

- `shm_open()` to create a shared-memory object.
- `ftruncate()` to allocate the required size.
- `mmap()` with `MAP_SHARED` to map the memory into the process address space.
- `fork()` to create the child process.
- A process-shared semaphore to coordinate communication.

The parent writes a message into shared memory and signals the semaphore. The child waits for the signal before reading the message.

Compilation:

```bash
gcc -Wall -Wextra -pthread src/shared_memory_ipc.c -o ~/SECURELAB/bin/shared_memory_ipc
```

Execution:

```bash
~/SECURELAB/bin/shared_memory_ipc
```

**Observed output:**

```text
Parent wrote message to shared memory.
Child received: Hello through shared memory
```

System-call verification:

```bash
strace -f -e trace=openat,close,ftruncate,mmap,munmap,unlink,unlinkat,clone,read,write ~/SECURELAB/bin/shared_memory_ipc
```

The trace showed:
- `openat()` opening the shared-memory object under `/dev/shm/`.
- `ftruncate()` allocating the shared-memory region.
- `mmap()` mapping the object using `MAP_SHARED`.
- `clone()` creating the child process.
- `munmap()` unmapping the shared memory.
- `unlinkat()` removing the shared-memory object after use.

## Observation

The pipe experiment successfully transferred a message from the parent to the child process using kernel-managed communication.

The shared-memory experiment also successfully transferred a message. Both processes accessed the same memory region, while a process-shared semaphore coordinated the communication.

The `strace` output confirmed the system calls involved in creating, accessing, and cleaning up the IPC mechanisms.

## Concept

**Inter-Process Communication (IPC):** Mechanisms that allow independent processes to exchange data and coordinate their activities.

**Pipes:** Kernel-managed communication channels that transfer data between processes through read and write operations. Ordinary pipes are generally unidirectional.

**Shared Memory:** A mechanism that allows multiple processes to access a common memory region. It can provide efficient data transfer because processes access the shared region directly.

**Synchronization:** Shared memory requires synchronization mechanisms such as mutexes and semaphores when processes access shared data concurrently.

**POSIX Shared Memory:** Provides named shared-memory objects that processes can create and map into their address spaces.

## Defense

Secure IPC requires protecting both the communication data and the IPC endpoints.

Recommended controls include:

- Restrict access to shared-memory objects using appropriate permissions, such as `0600`.
- Allow only authorized processes to access IPC resources.
- Close unused pipe file descriptors to prevent unintended access.
- Avoid unnecessarily inheriting or passing file descriptors to untrusted processes.
- Use synchronization mechanisms such as semaphores or mutexes to prevent inconsistent shared data.
- Remove shared-memory objects when they are no longer required.

## Verification

Both IPC mechanisms were tested successfully.

| Mechanism | Verification | Result |
|---|---|---|
| Pipe | Parent writes and child reads the message | Successful |
| Pipe | `strace` inspection | Pipe creation, process creation, read/write and cleanup observed |
| Shared memory | Parent writes and child reads the message | Successful |
| Shared memory | `strace` inspection | Shared-memory creation, mapping, process creation and cleanup observed |

The successful message transfers and system-call traces verified that both IPC mechanisms were functioning as expected.

## Reflection

If IPC endpoints are not properly protected, unauthorized processes may gain access to communication channels or shared data.

Unprotected shared memory can also lead to race conditions and inconsistent data when multiple processes access it concurrently.

Therefore, secure IPC requires appropriate permissions, controlled access to endpoints, synchronization and proper resource cleanup.

## Answers to "Think about it"

**Q16. How is a pipe different from shared memory?**

A pipe is a kernel-managed communication channel through which processes exchange data using read and write operations. It is generally unidirectional and transfers data between processes.

Shared memory allows multiple processes to access the same region of physical memory. It is generally more efficient for transferring large amounts of data because processes can directly access the shared region without repeatedly copying data through the kernel.

**Q17. Why does shared memory normally require synchronization?**

Multiple processes can access and modify the same shared memory region simultaneously. Without synchronization, concurrent operations can cause race conditions and inconsistent data.

Mechanisms such as mutexes and semaphores are used to coordinate access to shared data.

**Q18. What must be protected in secure IPC: data, endpoint, or both?**

Both must be protected.

- **Data:** Communication should be protected against unauthorized reading or modification.
- **Endpoint:** Access to the communication channel must be restricted to authorized processes.

For example, pipe file descriptors should not be unnecessarily inherited or exposed to untrusted processes.

## Evidence files

The following evidence should be placed in the `evidence/` subfolder:

- `pipe-output.png` – Successful message transfer from parent to child using a pipe.
- `pipe-strace.png` – System-call trace showing pipe creation, process creation and message transfer.
- `shared-memory-output.png` – Successful message transfer using POSIX shared memory.
- `shared-memory-strace.png` – System-call trace showing shared-memory creation, mapping and cleanup.


