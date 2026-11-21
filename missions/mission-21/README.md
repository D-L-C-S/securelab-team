# Mission 21: Who Protects the VM?

**Owner:** Rithvik
**Reviewed by:** Rahul
**Date:** 2026-11-18
**Environment:** Host: Windows 11, Intel Core i5-12500H, 16 GB RAM. Hypervisor: Oracle VirtualBox. Guest: Ubuntu 26.04.1 LTS, kernel 7.0.0-38-generic, x86_64, 4 vCPU / 4 GB RAM.

## Question
Which components does the guest operating system have to trust, and what extra attack surface does running inside a VM add?

## Prediction
Recorded after collecting the observations below (I did not write it beforehand).
I expected the guest to believe it runs on real hardware but to be seeing only virtual devices, all created and controlled by the hypervisor. That means the guest's security would depend on the hypervisor and the host OS as well as on its own kernel.

## Experiment
I drew the stack for my own computer and VM, using what the guest itself reports (`evidence/01-vm-observations.txt`):

```bash
systemd-detect-virt
lscpu | grep -Ei "hypervisor|model name|virtualization"
lspci | head -12
lsblk -d -o NAME,SIZE,MODEL
ip -br addr
systemctl is-active virtualbox-guest-utils
```

Key results:

- `systemd-detect-virt` -> `oracle`; `lscpu` -> `Hypervisor vendor: KVM`, `Virtualization type: full`, and the `hypervisor` CPU flag is set.
- CPU model shown to the guest: `12th Gen Intel(R) Core(TM) i5-12500H` (the host CPU model passes through).
- PCI devices are emulated: `440FX` host bridge and `PIIX3/PIIX4` chipset, `VirtualBox Graphics Adapter`, `Intel 82540EM Gigabit Ethernet`, `VirtualBox Guest Service`, `AC'97 Audio`, two USB controllers, `ICH8M SATA (AHCI)`.
- Disk: `sda 40G VBOX HARDDISK` (a file on the host presented as a disk) and `sr0 VBOX CD-ROM`.
- Network: `enp0s3 10.0.2.15/24`, VirtualBox's NAT network.
- `virtualbox-guest-utils` is `active`.

### Architecture diagram

```text
 INSIDE THE GUEST TRUST BOUNDARY
+---------------------------------------------------------------+
| Applications: ssh, gcc, my test programs         (user mode)   |
| Guest userspace: libc, systemd, virtualbox-guest-utils         |
|---------------------------------------------------------------|
| Guest kernel: Linux 7.0.0-38-generic          (kernel mode)    |
+---------------------------------------------------------------+
        | the guest kernel only ever sees virtual devices
+---------------------------------------------------------------+
| Virtual hardware (emulated by VirtualBox):                     |
| 4 vCPU, 4 GB RAM, VirtualBox graphics, Intel 82540EM NIC       |
| (10.0.2.15, NAT), SATA disk "VBOX HARDDISK" (a host file),     |
| USB, audio, Guest Service device                               |
+===============================================================+  <- hypervisor boundary
| Hypervisor: Oracle VirtualBox                                  |
| (CPU/memory virtualization, device emulation, NAT,             |
|  port forward 127.0.0.1:2222 -> guest port 22)                 |
|---------------------------------------------------------------|
| Host OS: Windows 11 (drivers, file system that stores the VM   |
| disk image)                                                    |
|---------------------------------------------------------------|
| Physical hardware: Intel i5-12500H (VT-x), 16 GB RAM, storage, |
| network card                                                   |
+---------------------------------------------------------------+
 OUTSIDE THE GUEST BOUNDARY - but the guest must trust all of it
```

## Observation
- The guest cannot tell the real hardware from the emulated hardware except by asking: the PCI list shows an emulated chipset and VirtualBox devices rather than the real laptop's hardware.
- The "disk" is a file in the host's file system, and the "network card" is software inside VirtualBox. Both are controlled from outside the guest.
- The guest reports a KVM-style hypervisor even though the product is VirtualBox. The guest only learns what the hypervisor chooses to tell it.

## Concept
**Trust boundary:** the line between what a component controls itself and what it must simply trust. For a guest OS the guest kernel is its own trusted computing base, but it also depends on the hypervisor, the host OS and the physical hardware underneath.
**Hypervisor:** software that creates and controls the virtual hardware a guest sees. Here VirtualBox is a hosted (type 2) hypervisor running on top of Windows.
**Virtualization adds a layer of dependency:** a bug or compromise below the guest affects everything above it.

## Defense
- Keep the hypervisor, host OS and guest additions updated.
- Turn off features that are not needed, such as shared clipboard, shared folders and drag-and-drop.
- Keep port forwards bound to the host's loopback address (as here) rather than to all interfaces, and never expose guest SSH to the public internet.
- Protect the VM disk image and snapshots like sensitive files on the host, because anyone who can read them can read the guest's data.
- Use snapshots so a compromised or broken guest can be rolled back.

## Verification
The diagram and the attack-surface paragraph are tied to the evidence: `evidence/01-vm-observations.txt` shows the emulated devices, the virtual disk, the NAT address and the active guest additions service, and the VirtualBox port forward is the documented lab setup (`127.0.0.1:2222 -> guest 22`).

## Reflection
Inside the guest, every control I tested (permissions, AppArmor, SSH, ASLR) depends on the guest kernel being trustworthy. If the hypervisor or the Windows host were compromised, those controls would not help, because the layer below can read or change the guest's memory and disk.

## One paragraph on the VM's additional attack surface
Running in a VM adds attack surface that a bare-metal machine does not have. The hypervisor emulates a whole set of devices for the guest (graphics adapter, Intel network card, SATA controller, USB, audio and a Guest Service device), and each emulated device is complex code that processes data the guest controls; a bug in one could let a malicious guest escape into the host. The guest additions (`virtualbox-guest-utils` is running) add features such as clipboard sharing that deliberately cross the boundary between guest and host. The NAT port forward (`127.0.0.1:2222 -> guest 22`) creates a path from the host into the guest's SSH service. And the guest's entire disk and snapshots are ordinary files in the Windows file system, so malware or a user on the host can read or alter them without going through any guest control. The guest therefore has to trust the hypervisor, the host OS and the host hardware as well as its own kernel.

## Answers to "Think about it"

**Q65. Which components are inside the guest OS trust boundary?**
The guest kernel, the guest's userspace (libraries, systemd, services, including the guest additions) and the applications running in the guest. Everything below the virtual hardware (hypervisor, host OS, physical hardware) is outside the boundary, although the guest depends on it.

**Q66. Which component controls the virtual hardware presented to the guest?**
The hypervisor (here Oracle VirtualBox). It decides the CPU time, memory, disk, network and other devices the guest sees.

**Q67. Why does virtualization create another layer of security dependencies?**
Because the guest's security now also depends on the hypervisor and the host OS. A vulnerability in emulated-device code (a VM escape) or a compromised host can undermine every control inside the guest, and the host can read the guest's memory and disk. The trusted computing base is larger than the guest kernel alone.

## Evidence files
- `evidence/01-vm-observations.txt` - what the guest reports about its virtual hardware, disk, network and guest additions.
- Architecture diagram and attack-surface paragraph above.
