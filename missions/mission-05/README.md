# Mission 05: Race Conditions and Mutex Synchronization

**Owner:** Ani  
**Reviewed by:** Pending  
**Date:** 2026-11-01  
**Environment:** Ubuntu 26.04.1 LTS, ARM64 (aarch64), GCC 15.2.0. Compiled using `-Wall -Wextra -O0 -pthread`.

## Question

How can concurrent access to shared data cause race conditions, lost updates, and inconsistent results? How can mutex synchronization prevent these issues?

## Prediction

When two threads increment a shared counter without synchronization, the final value may be lower than the expected result of 2,000,000.

This is because `counter++` is not an atomic operation. Both threads may read the same value before either writes its update, causing one increment to overwrite the other.

Using a mutex to protect the shared counter should prevent concurrent modifications and ensure the final result is always 2,000,000.

## Experiment

### Experiment 1: Unsynchronized Counter

Created a C program using two threads, each performing 1,000,000 increments on a shared counter without synchronization.

Compilation:

```bash
gcc -Wall -Wextra -O0 -pthread src/race_demo.c -o ~/SECURELAB/bin/race_demo
```

Executed the program 12 times.

**Observed output:**

```text
Expected result: 2000000

2000000
1736694
1780472
1387566
1640541
1270830
1721039
1226147
1361713
2000000

1310195
1381302
```

### Experiment 2: Mutex-Protected Counter

Modified the program to protect the shared counter using a pthread mutex.

The critical operation was protected using:

```c
pthread_mutex_lock(&lock);
counter++;
pthread_mutex_unlock(&lock);
```

Recompiled and executed the program 12 times.

**Observed output:**

All 12 executions produced:

```text
Final counter value: 2000000
```

## Observation

In the unsynchronized experiment, 10 out of 12 executions produced values lower than the expected result. The lowest observed value was 1,226,147.

Two executions happened to produce the expected result of 2,000,000.

This variation demonstrates that race conditions are timing-dependent and may not occur identically in every execution.

After introducing mutex synchronization, all 12 executions consistently produced the expected result of 2,000,000.

## Concept

**Race Condition:** Occurs when the outcome of concurrent operations depends on their execution timing or interleaving.

**Lost Update:** Occurs when concurrent threads overwrite each other's updates to shared data.

**Critical Section:** The portion of code that accesses or modifies shared resources. In this experiment, `counter++` is the critical operation.

**Mutex:** A mutual exclusion mechanism that ensures only one thread at a time can execute the protected critical section.

Note: In C, unsynchronized concurrent modification of a shared non-atomic variable constitutes a data race and results in undefined behaviour.

## Defense

Mutex synchronization using `pthread_mutex_lock()` and `pthread_mutex_unlock()` protects the critical section.

A thread must acquire the mutex before modifying the shared counter. Other threads attempting to enter the critical section must wait until the mutex is released.

This prevents concurrent updates and eliminates the lost-update problem in this experiment.

## Verification

The protection was verified by comparing the results of both experiments.

| Experiment | Expected value | Observed result |
|---|---:|---|
| Without mutex | 2,000,000 | Variable; 10 of 12 runs were lower |
| With mutex | 2,000,000 | 2,000,000 in all 12 runs |

The comparison demonstrates that mutex synchronization provides consistent access to shared data.

## Reflection

Without synchronization, concurrent operations can produce inconsistent results and corrupt shared data.

In security-sensitive applications, race conditions can be exploited when an attacker manipulates the timing between operations. For example, a time-of-check-to-time-of-use (TOCTOU) vulnerability may allow an attacker to change a file or its target between a security check and the subsequent operation.

Such vulnerabilities can lead to unauthorized access, data corruption, or privilege escalation.

## Answers to "Think about it"

**Q13. Why can the unsynchronized result be lower than expected?**

The `counter++` operation is not atomic. It involves reading the current value, incrementing it, and writing the updated value.

When two threads perform these operations concurrently, one thread may overwrite an update made by the other. This results in lost updates and an incorrect final counter value.

**Q14. Which region is the critical section?**

The critical section is the portion of code that accesses and modifies shared data.

In this program, `counter++` is the critical operation. The `pthread_mutex_lock()` and `pthread_mutex_unlock()` calls protect this operation by ensuring that only one thread can execute it at a time.

**Q15. Why can a race condition become a security vulnerability?**

A race condition can allow an attacker to exploit the timing between operations.

For example, in a file-permission check followed by a file operation, an attacker might change the file or its target between the check and the use. This could result in unauthorized access, corrupted data, or privilege escalation.

## Evidence files

- `race_unsafe.jpeg` – Shows the output of the unsynchronized counter, demonstrating lost updates.
- `race_safe_mutex.jpeg` – Shows the mutex-protected counter consistently reaching 2,000,000.
- `race_mutex_code_correct.jpeg` – Shows the C source code implementing mutex synchronization around the shared counter increment.

