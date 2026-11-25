# Mission 16 — Build Your First Container Sandbox

**Owner:** rks746  
**Reviewed by:** Pending  
**Date:** 2026-11-11  
**Environment:** Ubuntu 26.04.1 LTS, ARM64 (aarch64).

## Question
Install Docker only according to the official documentation or the course image instructions. Verify with a harmless Ubuntu container.

## Prediction

I expected a container to show its own process list, hostname and filesystem but to report the **same kernel version as the host**, because containers share the host kernel. I expected cgroup limits to be visible inside the container as numbers.

## Experiment

Docker Engine was installed following Docker's official Ubuntu instructions and verified with:

```bash
sudo docker run --rm hello-world        # printed "Hello from Docker!"
```

**Basic container output** (`evidence/m16_basic.txt`)

```bash
{
echo "== host kernel =="; uname -a
echo "== container kernel =="; sudo docker run --rm ubuntu:latest uname -a
echo "== container os =="; sudo docker run --rm ubuntu:latest cat /etc/os-release
} 2>&1 | tee evidence/m16_basic.txt
```

**Process isolation and namespaces** (`evidence/m16_namespaces.txt`)

```bash
sudo docker run -d --name demo ubuntu:26.04 sleep 600
HPID=$(sudo docker inspect -f '{{.State.Pid}}' demo); echo "host PID: $HPID"
{
echo "== host view ==";               ps -p $HPID -o pid,ppid,cmd
echo "== container view ==";          sudo docker exec demo bash -c 'ls /proc | grep -E "^[0-9]+$"'
echo "== container namespaces ==";    sudo ls -l /proc/$HPID/ns
echo "== host namespaces ==";         ls -l /proc/self/ns
} 2>&1 | tee evidence/m16_namespaces.txt
```

**cgroups: limits and accounting** (`evidence/m16_cgroups.txt`)

```bash
{
echo "== memory limit =="; sudo docker run --rm --memory=64m ubuntu:26.04 cat /sys/fs/cgroup/memory.max
echo "== cpu limit ==";    sudo docker run --rm --cpus=0.5 ubuntu:26.04 cat /sys/fs/cgroup/cpu.max
echo "== usage ==";        sudo docker stats --no-stream demo
} 2>&1 | tee evidence/m16_cgroups.txt
sudo docker rm -f demo
```

Notes on deviations from the handout:
- The handout's `docker run ubuntu:26.04 ps` was replaced by listing `/proc` directly, so I did not need to install extra packages inside the image.
- The first run used the tag `ubuntu:latest`, which resolved to Ubuntu 26.04.1 LTS (see `/etc/os-release` below). The later runs used `ubuntu:26.04`.

## Observation

### Same kernel, different userland

| | Output |
|---|---|
| Host | `Linux SecureLab 7.0.0-42-generic #42-Ubuntu SMP PREEMPT_DYNAMIC Thu Oct 15 08:06:44 UTC 2026 x86_64 GNU/Linux` |
| Container | `Linux cf735e5f1833 7.0.0-42-generic #42-Ubuntu SMP PREEMPT_DYNAMIC Thu Oct 15 08:06:44 UTC 2026 x86_64 GNU/Linux` |
| Container `/etc/os-release` | `Ubuntu 26.04.1 LTS (Resolute Raccoon)` |

The **kernel version and build are identical**; only the hostname (a container ID) differs. The container brings its own userland files but not its own kernel.

### One process, two views (PID namespace)

| View | Observation |
|---|---|
| Host | `sleep 600` is **PID 7494** (parent PID 7469) |
| Container | the same program is **PID 1**. Only four PIDs are visible: `1`, `6`, `12`, `13` (the `sleep`, plus the `docker exec` shell and the commands it ran) |

The container cannot see the host's other processes.

### Namespaces: host versus container

| Namespace | Host | Container `demo` | Different? |
|---|---|---|---|
| cgroup | `4026531835` | `4026532223` | yes |
| ipc | `4026531839` | `4026532221` | yes |
| mnt | `4026531841` | `4026532219` | yes |
| net | `4026531833` | `4026532224` | yes |
| pid | `4026531836` | `4026532222` | yes |
| time | `4026531834` | `4026532539` | yes |
| uts | `4026531838` | `4026532220` | yes |

Different numbers mean the container is in its own namespace for those resources. If the `user` numbers turn out to be equal, that means Docker's default setup does **not** use a separate user namespace, so root inside the container is root on the host as far as the kernel's user IDs are concerned.

### cgroups

| Check | Result |
|---|---|
| `--memory=64m` → `/sys/fs/cgroup/memory.max` | `67108864` (64 MiB in bytes) |
| `--cpus=0.5` → `/sys/fs/cgroup/cpu.max` | `50000 100000` (50 ms of CPU per 100 ms period = half a CPU) |
| `docker stats` for `demo` (no limits set) | CPU `0.00%`, memory `1.613 MiB / 3.319 GiB` (`0.05%`), network `3.17 kB / 126 B`, block I/O `0 B / 0 B`, PIDs `1` |

The `3.319 GiB` limit shown for `demo` is simply the VM's available RAM, since no limit was set for that container.

## Concept

- **Namespaces** give each container its own *view* of system resources: process IDs, network stack, mounts, hostname (UTS), IPC, cgroup root and time.
- **cgroups** *limit and account for* what a group of processes may consume: CPU, memory, I/O and the number of processes.
- A container is therefore **ordinary processes on the host kernel**, isolated by those two kernel features. It is not a separate machine.

### Host versus container architecture

```
            CONTAINERS                             VIRTUAL MACHINES
 +------------+ +------------+              +--------------+ +--------------+
 | App A      | | App B      |              | App A        | | App B        |
 | own PID,   | | own PID,   |              | Guest OS     | | Guest OS     |
 | net, mount | | net, mount |              | (own kernel) | | (own kernel) |
 | namespaces | | namespaces |              +--------------+ +--------------+
 | + cgroup   | | + cgroup   |              |   Hypervisor (virtual HW)    |
 +------------+ +------------+              +------------------------------+
 |   ONE shared host kernel  |              |        Host OS / kernel      |
 +---------------------------+              +------------------------------+
 |              Hardware     |              |           Hardware           |
 +---------------------------+              +------------------------------+
```

### VM versus container

| | Virtual machine | Container |
|---|---|---|
| Kernel | Own guest kernel | **Shares the host kernel** (confirmed by identical `uname -a`) |
| Isolation | Stronger, enforced by the hypervisor and hardware virtualization | Weaker, enforced by kernel namespaces, cgroups and policy |
| Start-up | Seconds to minutes | Under a second |
| Overhead | A full OS per VM | Very little |
| Main risk | Hypervisor escape | Kernel vulnerability or misconfiguration (container escape) |

## Defense

- **Namespaces** isolate what a container can *see*; **cgroups** limit what it can *consume*, which protects against a runaway or malicious container exhausting memory, CPU or process slots.
- Further hardening that Docker supports (not applied here): dropping capabilities, a read-only root filesystem, seccomp and AppArmor profiles, user-namespace remapping, and running as a non-root user.
- **Safety note:** access to the Docker daemon is effectively root access on Linux, so Docker was used only inside the lab VM.

## Verification

- Same kernel on host and container (`m16_basic.txt`) proves a container is not a VM.
- PID 7494 on the host versus PID 1 in the container (`m16_namespaces.txt`) proves PID namespace isolation.
- Different namespace identifiers for cgroup, ipc, mnt, net, pid, time and uts prove separate namespaces.
- `memory.max = 67108864` and `cpu.max = 50000 100000` prove the cgroup limits are enforced and visible from inside the container.

## Reflection

If namespaces were missing, a container process could see and signal every host process and share the host's network and mounts. If cgroups were missing, one container could starve the whole machine. The most surprising result was how thin the boundary is: a "container" is one host process with a different view, and its security rests on the shared kernel.

## Think about it

**Q47. Why does the container have its own process view?**  
Docker starts it in a new **PID namespace**. The same `sleep` process is PID 7494 to the host and PID 1 inside the container, and the container sees only its own handful of processes.

**Q48. Is a container the same thing as a virtual machine?**  
No. A VM runs its own kernel on virtual hardware under a hypervisor. A container runs as isolated processes on the host's kernel; both outputs showed kernel `7.0.0-42-generic`.

**Q49. Which resources can cgroups control?**  
CPU time, memory, block I/O, and the number of processes (PIDs), among others. I verified a memory limit of 64 MiB and a CPU limit of half a core, and `docker stats` showed per-container usage and PIDs.

## Evidence

- `m16_01_hello_world.png` - Docker works
- `m16_02_host_vs_container_kernel.png` - the identical kernel on host and container
- `m16_03_namespaces_host_vs_container.png` - PID 7494 versus PID 1, and the namespace IDs
- `m16_04_cgroup_limits.png` - the 64 MiB and half-CPU limits
- `m16_05_pidview_and_cleanup.png` - host has 196 processes, the container sees 3, and no containers are left over
