# Environment Record

The handout warns that results differ between machines, so fill in your row once your VM is up and update it if you change anything.

| Member | Host OS (Windows / macOS) | Host arch (x86-64 / Apple Silicon) | Hypervisor | Ubuntu version | Guest arch (`uname -m`) | gcc version | RAM / vCPU | SECURELAB-CLEAN snapshot taken? |
|---|---|---|---|---|---|---|---|---|
| Siddharth | Windows 11 | x86-64 (Intel i5-12500H) | VirtualBox (VMSVGA -> VBoxSVGA) | Ubuntu 26.04.1 LTS | x86_64 | gcc 15.2.0 (Ubuntu 15.2.0-16ubuntu1) | 4 GB / 4 vCPU | Yes (2026-10-11) |
| Ani | macOS | Apple Silicon | UTM | Ubuntu 26.04.1 LTS | aarch64 | gcc 15.2.0 (Ubuntu 15.2.0-16ubuntu1) | 4 GB / 2 vCPU | No (separate VM clone created) |
| Anvesh | Windows 11 | x86-64 (Intel Core Ultra 7 255H) | VirtualBox (VMSVGA -> VBoxSVGA) | Ubuntu 26.04.1 LTS | x86_64 | gcc 15.2.0 (Ubuntu 15.2.0-16ubuntu1) | 4 GB / 4 vCPU | Yes (2026-11-15) |
| Rahul | | | | | | | | |
| Rithvik | | | | | | | | |

## Standard compile flags (record deviations in the mission README)

- Default: `gcc -Wall -Wextra -O0 -g <file>.c -o ~/securelab/bin/<name>`
- Threads (Mission 5): add `-pthread`
- Mission 11 protected build: `-fstack-protector-strong -fPIE -pie`
