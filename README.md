# SECURELAB Team Repo (CS5101 Secure Operating Systems)

Team: Siddharth, Ani, Anvesh, Rahul, Rithvik

## How this repo works

```
missions/mission-01 ... mission-22/
    README.md      <- evidence write-up (filled-in copy of templates/evidence-template.md)
    src/           <- C / Bash source for that mission
    evidence/      <- screenshots, strace output, getfacl dumps, etc.
templates/         <- evidence template (don't edit the copies' structure)
final-report/      <- Mission 22 report
ENVIRONMENT.md     <- everyone's VM details (fill in your row)
TEAM.md            <- who owns what
```

## Ground rules

1. **One person owns each mission** (see TEAM.md). Owner writes the README and commits the code and evidence.
2. **Everyone still runs the experiments in their own VM**, because the final challenge and the viva will need everyone to understand them.
3. Work on a branch per mission (`mission-05-race`), open a PR, and have one teammate review it before merging to `main`.
4. **Never commit binaries.** Compile into `~/securelab/bin` on your VM, not into the repo.
5. Write your **prediction before** running the experiment, and keep the command and its output together.
6. A screenshot with no explanation is not evidence.
7. Experiment only inside your own VM. No scanning or attacking anything you don't own.

## VM setup by laptop type

All five of you need your own Ubuntu Desktop 26.04 LTS VM (2-4 vCPU, 6-8 GB RAM, 40 GB dynamic disk, NAT).

### Windows (4 of you)
- Use **VirtualBox** and pick the **AMD64** Ubuntu image.
- Turn on virtualization (Intel VT-x / AMD-V) in BIOS if the VM won't start.
- If VirtualBox is very slow or complains about Hyper-V, Windows features like Hyper-V, WSL2, Virtual Machine Platform and Memory Integrity can compete with it. Turn them off if you can.
- Don't use WSL instead of a VM. Missions 9, 16, 17, 19 and 20 (capabilities, Docker, AppArmor, hardening, SSH) need a full Ubuntu with its own kernel.

### Mac (1 of you)
- **Apple Silicon (M1-M4):** get the **ARM64** Ubuntu image. Check with your instructor first, because the handout says to use their prebuilt ARM64 VM if one is provided. If VirtualBox is troublesome, **UTM** is a common alternative (still ARM64 Ubuntu).
- **Intel Mac:** same as Windows (VirtualBox + AMD64).
- Heads up: Mission 10/11 results (checksec, stack protections) can differ between ARM64 and AMD64, so note your architecture in every write-up.

### Everyone, after install
```
uname -a && uname -m
sudo apt update && sudo apt upgrade -y
```
Then **shut down and snapshot as `SECURELAB-CLEAN`**.

Then install the lab tools:
```
sudo apt install -y build-essential gcc gdb strace procps psmisc acl libcap2-bin openssh-server apparmor apparmor-utils net-tools iproute2 lsof file binutils
mkdir -p ~/securelab/{src,bin,evidence,notes}
```

### Git inside the VM
```
sudo apt install -y git
git config --global user.name "Your Name"
git config --global user.email "you@example.com"
git clone <repo-url> ~/securelab-team
```
(Use a GitHub personal access token or SSH key. Do not expose SSH from the VM to the internet, per Mission 20.)

## Snapshots to take
- `SECURELAB-CLEAN` right after the first update
- Before Mission 16 (Docker)
- Before Mission 19 (hardening)
- Before Mission 22
