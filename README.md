> **Note:** This project is not affiliated with Synology Inc. and is neither supported nor endorsed by Synology.
> There is no support. Use at your own risk.

# abb-linux-agent

[![Kompiliertest](https://github.com/mthax/abb-linux-agent/actions/workflows/kompiliertest.yml/badge.svg?branch=main)](https://github.com/mthax/abb-linux-agent/actions/workflows/kompiliertest.yml)

**Synology Active Backup for Business Agent for Proxmox, Fedora, Gentoo and newer Linux kernels.**

> **Known Synology bug: backups of current XFS fail at 100 %.**
> Active Backup for Business on the NAS (reproduced with 3.2.3-25557 and 3.2.4-25568) cannot read XFS file systems that have the features `exchange`, `parent` or `metadir`. Its `fuse-xfs` reports `Superblock has unknown incompatible features` and crashes, and the NAS marks the finished backup as failed. Current `mkfs.xfs` (xfsprogs 7.3 on our test machines) enables these features by default; Fedora 45 Server installs on XFS by default, so a fresh installation is affected, as is any other system whose XFS was created with a current xfsprogs. This is a fault in Synology's NAS package, not in this fork, the agent or the kernel module, and it cannot be fixed here. **It was reported to Synology in a support ticket on 2026-12-31**; no fix is available yet. ext4 and XFS without these features are not affected. Check with `xfs_db -r -c version <device>`; details under [Supported file systems](#supported-file-systems).

This fork of [Peppershade/abb-linux-agent](https://github.com/Peppershade/abb-linux-agent) was created to make the agent installable on **Proxmox VE and Proxmox Backup Server**. Synology's installer aborts there because the kernel headers have different names on Proxmox, and Synology's kernel module does not support kernels above 6.14. Since release 1.1.0 there is also a path for **Gentoo**, where Synology's installer does not run at all for lack of `dpkg`; it is still work in progress. Release 1.2.0 adds **Fedora**, with repackaged RPM packages.

The agent backs up a Linux machine to a Synology NAS at block level. To do so, it builds the kernel module `synosnap` on the machine via DKMS. This repository contains the modified module sources, one build script each for Debian and Fedora that repackages Synology's original installer with them, and for Gentoo an installation script that works without `dpkg` and DKMS.

The rest of the documentation (`FORK.md`, `ANLEITUNG.md`, `changelog.md`, `TODO.md`) is in German.

| | |
|---|---|
| Intended for | Proxmox VE, Proxmox Backup Server, and Debian and Ubuntu with a kernel above 6.14; Fedora 45 ([Fedora](#fedora)); Gentoo is work in progress ([Gentoo](#gentoo)) |
| Backed up | ext2, ext3, ext4 and XFS, also on LVM. **Not ZFS, not Btrfs**; on Proxmox this means the host system, not the guests ([details](#supported-file-systems)) |
| Status | Release 1.2.1: Synology agent 3.2.4-5568 of 2026-12-21 with unmodified programs, kernel module `synosnap` 0.12.1206 |
| New in 1.2.1 | On Gentoo, the installation script writes a mask so that `revdep-rebuild` no longer reports `abb-cli` as broken. The kernel module is unchanged from 1.0.5, the installers for Debian, Ubuntu, Proxmox and Fedora are unchanged from 1.2.0 |
| Tested | Full and incremental backup on Proxmox VE 9, Proxmox Backup Server 4 and Ubuntu 26.04 (ext4). On Gentoo and Fedora 45 installation, module and login work; the backup fails there because of the Synology bug above ([overview](#tested)). Restore has not been tested anywhere |

## Quick start

On the target machine (Debian, Ubuntu or Proxmox, x86_64). Create a way back first: a snapshot or a backup. Fedora and Gentoo have their own procedures, see [Fedora](#fedora) and [Gentoo](#gentoo).

```bash
sudo apt install git unzip wget
git clone --branch v1.2.1 https://github.com/mthax/abb-linux-agent.git
cd abb-linux-agent
wget -O original.zip 'https://global.synologydownload.com/download/Utility/ActiveBackupBusinessAgent/3.2.4-5568/Linux/x86_64/Synology%20Active%20Backup%20for%20Business%20Agent-3.2.4-5568-x64-deb.zip'
unzip original.zip -d original
bash build-tools/build.sh original/install.run
sudo bash install.run
sudo abb-cli -c
```

Check:

```bash
sudo dkms status
sudo abb-cli -s
```

- `wget` downloads Synology's original installer 3.2.4-5568 (Linux, x64, deb) from the [Synology archive](https://archive.synology.com/download/Utility/ActiveBackupBusinessAgent/3.2.4-5568). `build.sh` repackages it with this fork's module and aborts if it is not exactly this version.
- `abb-cli -c` asks for the address, user and password of the NAS and is not needed for an update. `abb-cli -h` lists all commands.
- `dkms status` should show `synosnap/0.12.1206, <Kernel>, x86_64: installed`.
- Every step with checks and expected output, up to a verified backup, is described in [ANLEITUNG.md](ANLEITUNG.md).

## Supported file systems

Which file systems are backed up is determined by Synology's agent. This fork changes nothing about that. According to [Synology](https://kb.synology.com/en-us/DSM/help/ActiveBackup/activebackup_business_requireandlimit?version=7), the following applies to Linux:

| | |
|---|---|
| File systems | ext2, ext3, ext4, XFS |
| Devices | `/dev/sdX`, `/dev/hdX`, `/dev/vdX`, `/dev/nvmeX`, `/dev/mdX` |
| Not backed up | Drives with 4Kn sectors, external devices |
| Destination on the NAS | Volume with Btrfs |

- The agent program 3.2.4 itself knows no other file systems; apart from these it only recognizes LVM, swap and VFAT.
- Volumes on LVM are backed up even though Synology's device list does not mention them (confirmed in our own operation with ext4 on LVM).
- **XFS with the features `exchange` or `parent` cannot be backed up at present.** The backup transfers all data and then fails at 100 %: at the end the NAS opens the backed-up file system with its own `fuse-xfs`, which reports `Superblock has unknown incompatible features` and crashes. Reproduced with Active Backup for Business 3.2.3-25557 and 3.2.4-25568 on the NAS, using test file systems from xfsprogs 7.3: without `exchange` and `parent` (`mkfs.xfs -m metadir=0 -i exchange=0 -n parent=0`) `fuse-xfs` works, also with `nrext64` and `bigtime`; with `exchange` it crashes. `xfs_db -r -c version <device>` shows the features (`EXCHANGE`, `PARENT`, `METADIR`). They cannot be removed from an existing file system. This is a fault in Synology's NAS package, not in the agent or the module, and was reported to Synology on 2026-12-31; Current `mkfs.xfs` (xfsprogs 7.3 on our test machines) enables these features by default; Fedora 45 Server installs on XFS by default, so a fresh installation is affected, as is any other system whose XFS was created with a current xfsprogs.
- On Proxmox, therefore, only the system on ext4 or XFS is covered. Plan a different method for ZFS pools and for guest volumes on LVM-thin.

## Tested

As of 2026-12-31, module `synosnap` 0.12.1206. ✓ confirmed, ✗ fails, – not tested.

| | Proxmox VE 9 | Proxmox Backup Server 4 | Ubuntu 26.04 | Gentoo | Fedora 45 |
|---|:-:|:-:|:-:|:-:|:-:|
| Kernel | `7.3.11-1-pve` | `7.3.9-1-pve` | `7.0.0-56-generic` | `7.4.0-gentoo` | `7.3.11-300.fc45` |
| Root file system | ext4 on LVM | ext4 on LVM | ext4 on LVM | XFS | XFS on LVM |
| Installation, module builds and loads | ✓ | ✓ | ✓ | ✓ | ✓ |
| Login to the NAS | ✓ | ✓ | ✓ | ✓ | ✓ |
| Full backup | ✓ | ✓ | ✓ | ✗ ¹ | ✗ ¹ |
| Incremental backup | ✓ | ✓ | ✓ | – | – |
| Reboot, module loads again | ✓ | ✓ | – | ✓ | ✓ |
| Change tracking survives the reboot | ✓ | ✓ | – | – | – |
| Module rebuilt for a new kernel | – | – | – | ✓ | – |
| Secure Boot with enrolled key | – | – | – | – | ✓ |
| Removal | – | – | – | – | ✓ |

¹ Not a fault of this fork: the NAS cannot read XFS created by a current `mkfs.xfs`, see [Supported file systems](#supported-file-systems). All data is transferred, then the NAS marks the backup as failed.

Also not tested: ext2, ext3 and XFS without the new features; RHEL, Rocky and Alma; unmounting and mounting a backed-up volume during operation; targeted write load during a backup.

Restore is not tested and not planned, neither of individual files nor of the whole machine. Too much of it depends on hardware, boot method and disk layout; a test here would cover only a small part of the cases. Anyone who wants to rely on the backup should verify the restore on their own system.

**Test it yourself before using it in production:** first install it on a machine that can be rolled back (snapshot or backup), run a backup there and verify a restore.

<details>
<summary>Individual tests and results</summary>

As of 2026-12-31, with release 1.0 unless stated otherwise. In the module, releases 1.0.1 to 1.0.5 only change the response to a duplicate `IOCTL_TRANSITION_INC`, error paths (accounting after a read error, releasing a lock, cleaning up a memory area) and the download of the debug package in `genconfig.sh`. Of these, release 1.0.3 (Proxmox Backup Server 4) and the state of release 1.0.5 (Proxmox VE 9) are confirmed in operation, see the table; the changed error paths themselves have only been checked in the source code, the download of the debug package only with mocks. Release 1.1.0 does not change the module (still 0.12.1206); new there are the reproducible build, which was used for the tests on Proxmox VE 9, and the path for [Gentoo](#gentoo). Release 1.2.0 does not change the module either; new is the path for [Fedora](#fedora). Release 1.2.1 only changes the installation script for Gentoo (mask for `revdep-rebuild`).

| What | Where | Result |
|---|---|---|
| Compile test via DKMS | the four kernels of the [compile test](#compile-test) | Module builds, `vermagic` matches the target kernel |
| Building the installer (`build.sh`) | Debian 13 | The built installer differs from Synology's original only in the intended places; programs, permissions and owners of the agent package are identical |
| Fresh installation | Proxmox Backup Server 4, kernel `7.3.9-1-pve` | Installer fetches `proxmox-headers-<Kernel>`, the metapackage of the kernel series and `dkms`; no Debian headers |
| DKMS build and loading the module | Proxmox Backup Server 4, kernel `7.3.9-1-pve` | no errors in the kernel log |
| Update from agent 3.2.0-5055 with the upstream's `synosnap` 0.12.12 | Ubuntu 26.04, kernel `7.0.0-56-generic` | old module unloaded and removed, new one built and loaded, agent stays logged in to the NAS |
| Update with two kernels installed | Ubuntu 26.04, running `7.0.0-48-generic`, plus `7.0.0-56-generic` | Module built for both kernels, initramfs of both kernels regenerated |
| Login to the NAS (`abb-cli -c`) | NAS with Active Backup for Business 3.2.3 | accepted, although the agent is newer |
| Full backup of the system volume | Proxmox Backup Server 4, ext4 on LVM, around 16 GB | completed in around three minutes, no errors in the kernel log; swap and a disk with ZFS were skipped as expected |
| Full backup after the update | Ubuntu 26.04, kernels `7.0.0-56-generic` and `7.0.0-48-generic`, each with `/boot` (ext4) and `/` (ext4 on LVM) | completed, no errors in the kernel log; as expected, a full backup after the module change (251 GB in around nine minutes on the second machine) |
| Subsequent incremental backup | Ubuntu 26.04, kernel `7.0.0-56-generic` | builds on the module's change tracking and completes in just over a minute |
| Subsequent incremental backup | Proxmox Backup Server 4, kernel `7.3.9-1-pve`, release 1.0.3 | builds on the module's change tracking and completes in 25 seconds, no errors in the kernel log or in the agent's log |
| Reboot | Proxmox Backup Server 4, kernel `7.3.9-1-pve`, release 1.0.3 | Module is loaded from the initramfs and takes over the change tracking (`journal merged`), no errors in the kernel log; the agent stays logged in, the next backup continues incrementally |
| Installation | Proxmox VE 9, kernel `7.3.11-1-pve`, state after release 1.0.5 (module 0.12.1206, reproducible build) | Installer completes without errors, installs the Proxmox headers, DKMS builds the module, it loads and is in the initramfs, the agent's service is running; then login to the NAS and first full backup of the host system (27 GB in around one and a half minutes) and a subsequent incremental backup, no errors in the kernel log |
| Reboot | Proxmox VE 9, kernel `7.3.11-1-pve`, state after release 1.0.5 (module 0.12.1206) | Module is loaded from the initramfs and takes over the change tracking (`journal merged: 13 records applied, 0 dropped`), the device stays in incremental mode, the agent logs in to the NAS again; the first backup after that is still pending |
| Building, loading and unloading the module | Gentoo, self-built kernel `7.4.0-gentoo`, gcc 16.2, module 0.12.1206 | builds without warnings and without source changes, detects the same kernel features as for `7.3.11-1-pve`; loads and unloads without errors in the kernel log |
| Installation with `install-gentoo.sh` | Gentoo, kernel `7.4.0-gentoo`, systemd, `/` on XFS, no initramfs | Module loaded, the agent's service is running, `abb-cli -s` reports "No connection found"; reinstallation over the existing state without errors |
| Guard and hook for kernel updates | Gentoo, kernel `7.4.0-gentoo`, hook invoked by hand and by a real `make install` | a module with the wrong kernel identifier is not loaded; the hook rebuilds it, leaves a loaded module untouched and does not abort on an error |
| Kernel rebuild and reboot | Gentoo, kernel `7.4.0-gentoo` rebuilt under the same version, module 0.12.1206, agent not logged in | `make install` builds the module for the new kernel; after the reboot `systemd-modules-load` loads it, the agent's service is running, no failed unit |
| Building the installer (`build-rpm.sh`) | Fedora 45 | two runs under different conditions are bit-identical; the packages differ from Synology's originals only in the module sources, the version and `DRIVER_INFO`; a foreign or modified original is rejected |
| Installation with Secure Boot, key not enrolled | Fedora 45 Server, kernel `7.3.11-300.fc45.x86_64`, SELinux "enforcing", `/` on XFS on top of LVM | Installer completes without errors, DKMS builds and signs the module, it is in the initramfs, the agent's service is running; the kernel rejects the module as expected, and the installer lists the steps to resolve this. SELinux denied nothing to the agent or the module |
| Repeated installation, forced reinstallation, update to a higher module version | same Fedora VM, module not loaded | an identical state is left untouched; with a higher version the module is replaced and the version is updated in the agent's records; the agent's data is preserved |
| Enrolling the key, reboot with the module | same Fedora VM, module 0.12.1206, `/` on XFS on top of LVM, agent not logged in | `mokutil --test-key` reports `is already enrolled`; the module loads from the initramfs at boot, and Synology's initramfs script completes without errors with `/` on XFS on top of LVM (in the kernel log `root block device`, `lvm vgchange`, `mounting … as xfs`). The system is `running`, no unit has failed (`systemd-modules-load` active), the agent's service is running, `/` is mounted `rw` as normal, SELinux denied nothing, and the agent did not rebuild the initramfs again. `abb-cli -s` reports "No connection found" |
| Removal with `dnf remove` | same Fedora VM, module not loaded | Packages, DKMS module, SELinux module, service and the part in the initramfs are gone; only empty directories and the DKMS key remain |

</details>

Known peculiarities:

- Up to release 1.0, the module rejected the second transition to incremental mode, which the agent requests after every backup, just like Synology's original. The kernel log then showed `device specified is not in active snapshot mode: -22`, the agent's log `Failed to transition`. This was only a message; since release 1.0.1 the module reports success and the lines no longer appear (confirmed with release 1.0.3).
- On a host with containers (Proxmox VE), the module writes `failed to find the dentry in current mount namespace: -2` to the kernel log, occasionally during operation, and in larger numbers when the containers start after a reboot (45 lines in five minutes with ten containers). The line appears when a file system from another mount namespace is remounted read-only; the call is then passed on to the kernel unchanged. This had no effect on the backup of the host. On Gentoo with systemd 262 the line also appears a few times in the kernel log without containers, when the first services start after the module is loaded. On Fedora 45 without containers it appears 16 times in the kernel log at boot (seconds 1 to 6), without consequences.

## Compile test

The compile test builds the module via DKMS against these kernels, without the Synology installer and without installing or loading anything:

| Kernel | Distribution |
|---|---|
| `7.3.9-1-pve` | Proxmox Backup Server 4 |
| `7.3.11-1-pve` | Proxmox VE 9 |
| `7.0.14-36-pve` | Proxmox VE 9, Proxmox Backup Server 4 |
| `7.0.0-56-generic` | Ubuntu 26.04 |
| `7.3.11-300.fc45.x86_64` | Fedora 45 |

- A passed test only means that the module builds. No automated test checks backup and restore.
- It exists twice with the same kernels, images and build steps: `.gitlab-ci.yml` for the GitLab project where development takes place, and `.github/workflows/kompiliertest.yml` for the public mirror on GitHub. The badge above and the [runs in GitHub Actions](https://github.com/mthax/abb-linux-agent/actions/workflows/kompiliertest.yml) show the result.
- Kernels are added in both files. Triggers and details are in [FORK.md](FORK.md#kompiliertest).
- The upstream's kernel table (6.12 to 7.0) applies to its module on the older Synology base and is not transferable.

## What the fork changes

- **Proxmox:** On kernels with the suffix `-pve`, the installer requires `proxmox-headers-<Kernel>` and the metapackage of the kernel series instead of `linux-headers-<Kernel>`. Operational specifics, such as kernel updates and switching the kernel series, are described in [FORK.md](FORK.md#proxmox).
- **Newer kernels:** `freeze_super()` with a third argument (from 6.17), no private flag on bit 28 of `bio->bi_opf` any more (the kernel uses it itself; in 6.17 and 6.18 this led to corrupted files), replacement for `strncpy()` (missing from 7.3).
- **Own module version:** `0.12.1206` instead of `0.12.12`, so that dpkg and DKMS can tell the module from Synology's original.
- **Verified input:** The build aborts if the original installer is not the expected version.
- **Module fixes (releases 1.0.1 to 1.0.5):** no more error message on the second transition to incremental mode, three error paths corrected (accounting after a read error, releasing a lock, cleaning up a memory area), and `genconfig.sh` downloads the debug package via `apt-get download` with authenticity verification.
- **Installer:** The agent is reinstalled even if the agent version is the same when only the module has changed; the build is reproducible (from release 1.1.0).
- **Fedora (from release 1.2.0):** own build script for Synology's RPM installer; DKMS signs the module, and with Secure Boot the installer says what needs to be done, see [Fedora](#fedora).
- **Gentoo (from release 1.1.0, work in progress):** own installation script without `dpkg` and DKMS, with a hook for kernel updates, see [Gentoo](#gentoo).

All changes with their locations, the versioning scheme and the synchronization with the upstream are described in [FORK.md](FORK.md).

## Requirements on the target machine

Fedora and Gentoo have different requirements, see [Fedora](#fedora) and [Gentoo](#gentoo).

- x86_64, Debian, Ubuntu or Proxmox with `apt` and `dpkg`
- Access to the package repositories: the installer installs the kernel headers, `dkms` and `make` itself.
- `gcc`
- `/boot/System.map-<Kernel>` for the kernel the module is built for
- Secure Boot: The module is not signed with a trusted key. Either disable Secure Boot or enroll your own key, see [FORK.md](FORK.md#proxmox).

## Building

Applies to Debian, Ubuntu and Proxmox. On Fedora, `build-rpm.sh` builds the `install.run` ([Fedora](#fedora)); on Gentoo none is built ([Gentoo](#gentoo)).

Requirements for `build-tools/build.sh`: Linux with `dpkg-deb`, `tar`, `gzip` and `sha256sum`. The build is reproducible: the same state produces a bit-identical `install.run` from the same original, and the script prints its SHA-256 checksum at the end. You can build on the target machine or on another machine; in that case copy `install.run` over.

The script:

1. unpacks the original installer and verifies the SHA-256 checksums of the two packages it contains,
2. replaces the sources in the `synosnap` package with those from `build-tools/patches/synosnap/`, sets the module version and leaves the automatic DKMS build enabled from Debian 12 onwards,
3. enters the module version in the `DRIVER_INFO` file of the agent package; otherwise the package remains unchanged,
4. replaces the fixed package list in the installation script with `kernel_packages.sh` and includes `agent_driver_info.sh`, so that the agent is reinstalled even if the agent version is the same when only the kernel module has changed,
5. writes the new `install.run` to the current directory (or to `OUTPUT_DIR`).

The built `install.run` contains proprietary programs by Synology. It does not belong in this repository and is not distributed publicly.

## Installing and updating

First installation and update work the same way on Debian, Ubuntu and Proxmox, with `sudo bash install.run`. The same goes for Fedora, with the installer built there ([Fedora](#fedora)); on Gentoo use `install-gentoo.sh` ([Gentoo](#gentoo)).

- During an update, the installer replaces the agent if its build number is higher than the installed one, and the module if its version is higher.
- The "Active Backup for Business" package on the NAS should be at least as new as the agent.
- After a change of the module, the first backup is a full backup, according to Synology.
- Do not update while a backup is running.

## Fedora

**Status:** Building, installing, updating and removing are tested on a VM with Fedora 45 Server (kernel `7.3.11-300.fc45.x86_64`, Secure Boot on, SELinux "enforcing"). Enrolling the key and the reboot are tested as well: the module loads from the initramfs at boot, the service is running. Login to the NAS works (`abb-cli -s` reports `Idle`). **Not tested** there so far are full and subsequent backup, change tracking across a reboot, a kernel update with a DKMS rebuild and other Red Hat-like systems. With Secure Boot, the module only loads once the key is enrolled. Design and rationale are described in [FORK.md](FORK.md#fedora).

Synology offers a separate installer with RPM packages for Red Hat-like systems, officially for Fedora 38 to 42. On Fedora 45, `rpm` rejects these packages, and the included module does not support the kernel. `build-tools/build-rpm.sh` repackages them with this fork's module. The result is real RPM packages: they are listed in the package database, DKMS rebuilds the module on kernel updates, and `dnf remove` removes them again.

### Installing

Create a way back first (snapshot of the VM or a backup). The running kernel must be the latest one from the package repositories, because Fedora only provides the headers (`kernel-devel`) for that one; otherwise run `sudo dnf upgrade` first and reboot.

```bash
sudo dnf install git unzip rpm-build cpio
git clone --branch v1.2.1 https://github.com/mthax/abb-linux-agent.git
cd abb-linux-agent
curl -fL -o original.zip 'https://global.synologydownload.com/download/Utility/ActiveBackupBusinessAgent/3.2.4-5568/Linux/x86_64/Synology%20Active%20Backup%20for%20Business%20Agent-3.2.4-5568-x64-rpm.zip'
unzip original.zip -d original
bash build-tools/build-rpm.sh original/install.run
sudo bash install.run
```

- Download the RPM installer (`…-x64-rpm.zip`), not the one for Debian. `build-rpm.sh` aborts if it is not exactly this version.
- Build as a normal user, on the target machine or on another Fedora system. This takes around 40 seconds.
- The installer fetches `kernel-devel` for the running kernel, `make`, `bc` and `dkms` itself; `gcc` comes along as a dependency.

Check:

```bash
rpm -q synosnap synology-active-backup-business-linux-service
sudo dkms status
modinfo -F signer synosnap
lsmod | grep synosnap
sudo abb-cli -s
```

- `dkms status` shows `synosnap/0.12.1206, <Kernel>, x86_64: installed`, `modinfo` shows `DKMS module signing key`.
- `abb-cli -s` reports `No connection found` before login.
- If `lsmod` shows nothing, Secure Boot is usually the reason (next section).

Without Secure Boot, or if the key is already enrolled, the next step is to log in with `sudo abb-cli -c`.

### Secure Boot

`mokutil --sb-state` shows whether it is on. DKMS signs the module with its own key during the build. As long as this key is not enrolled, the kernel rejects the module (`Key was rejected by service`), and there is no backup. The installer completes anyway and lists these steps at the end:

```bash
sudo mokutil --import /var/lib/dkms/mok.pub
sudo reboot
```

1. `mokutil` asks for a one-time password; it is only needed for the next boot.
2. During the reboot, a blue screen (MOK manager) appears **on the machine's console** (not reachable via SSH). There, **press any key within a few seconds**, otherwise the machine continues to boot normally. Then: "Enroll MOK", "Continue", "Yes", enter the password, "Reboot". If no key was pressed, repeat both commands.
3. After that, `lsmod | grep synosnap` must show the module, and `mokutil --test-key /var/lib/dkms/mok.pub` reports `is already enrolled`.

This is needed once, and also covers later kernels and module versions, as long as `/var/lib/dkms/mok.key` is preserved. By enrolling the key you trust every module signed with it; the file `mok.key` is readable only by root and should stay that way.

Until the module loads, `systemd-modules-load.service` counts as failed, and the agent tries again every time its service starts: it calls `dkms install`, and DKMS regenerates the initramfs in the process. After the installation, therefore, only reboot once `pgrep dracut` no longer shows anything.

### Kernel updates

During `dnf upgrade`, DKMS builds the module for the new kernel before that kernel's initramfs is created. The matching headers come along because on Fedora `dkms` brings in the package `kernel-devel-matched`. This was read from the packages and hooks; a kernel update itself has not been tested.

- Check before the reboot: `sudo dkms status` lists the new kernel with `installed`.
- Fedora moves to new kernel series within a release (e.g. 7.3 to 7.4), earlier than Debian or Proxmox. If the module does not build against it, the new kernel boots without the module and therefore without backup. In that case, select the previous kernel in the boot menu until there is a new version of this fork. Even if it builds, the replicated kernel structures must match the new series ([Limitations and risks](#limitations-and-risks)).

### New version of this fork

Update the checkout, then run `build-rpm.sh` and `install.run` as for the first installation. The installer replaces the module if its version is higher and enters it in the agent's records; login and logs are preserved. Not while a backup is running.

### Removing

```bash
sudo dnf remove synology-active-backup-business-linux-service
sudo dnf remove synosnap
sudo rmdir /opt/Synology
```

- In this order: first the agent, then the module. `synosnap` also removes the DKMS module, the SELinux module and its part in the initramfs, as well as the snapshot data on the mounted file systems.
- `rpm` reports "remove failed" twice for files that Synology's script has already deleted itself; this is harmless.
- What remains: `dkms`, `kernel-devel` and the build tools, the key under `/var/lib/dkms` and the empty directories `/etc/kernel/postinst.d` and `/etc/kernel/prerm.d`.

### Limitations on Fedora

- Other Red Hat-like systems (RHEL, CentOS Stream, Rocky, Alma) are not tested. RHEL 6 is not supported; Synology's old module 0.10.19 for it is not included.
- Before the rebuild, Synology's installer creates a copy of the initramfs (`/boot/initramfs-<Kernel>.img.old-syno`). On Fedora it is no use as a way back: by then DKMS has already regenerated the initramfs with the module. If the machine does not boot, select the rescue entry or an older kernel in the boot menu.
- The packages are not signed; `dnf upgrade` does not update them.

## Gentoo

**Status: work in progress.** On a Gentoo VM with a self-built kernel `7.4.0-gentoo`, building and loading the module, the installation and starting the agent service work. The hook for kernel updates has been tested there by invoking it by hand; with a real `make install` it rebuilds the module for a newly built kernel and leaves it in place if the kernel is unchanged, and after the reboot into the new kernel it is loaded. Login to the NAS works. Backup and a reboot with change tracking active have not been tested yet. Design and rationale are described in [FORK.md](FORK.md#gentoo).

The quick start above does not apply to Gentoo: there is no `dpkg` there, and therefore no `install.run` either. Instead, `build-tools/install-gentoo.sh` installs directly from Synology's original, without DKMS.

### Requirements

- x86_64, systemd (OpenRC is not supported), `gcc`, `make`, `git`, `wget`, `unzip`; `ar` and `xz` are present on Gentoo anyway.
- `/` on ext4 or XFS ([Supported file systems](#supported-file-systems)).
- The built kernel source tree, reachable as `/lib/modules/<Kernel>/build` (this is the case with `make modules_install` from `/usr/src/linux`), with `.config` and `System.map`.
- These kernel options, built in:

| Option | Purpose |
|---|---|
| `CONFIG_MODULES`, `CONFIG_MODULE_UNLOAD` | load the module and unload it when updating |
| `CONFIG_FTRACE`, `CONFIG_FUNCTION_TRACER`, `CONFIG_DYNAMIC_FTRACE` | the module uses these to hook into the mount calls |
| `CONFIG_KPROBES` | determine addresses of kernel functions |
| `CONFIG_KALLSYMS`, `CONFIG_KALLSYMS_ALL` | resolve kernel symbols |

Set and check them (or use `make menuconfig`; the tracers are under "Kernel hacking"):

```bash
cd /usr/src/linux
sudo scripts/config --enable MODULES --enable MODULE_UNLOAD --enable FTRACE --enable FUNCTION_TRACER --enable DYNAMIC_FTRACE --enable KPROBES --enable KALLSYMS --enable KALLSYMS_ALL
sudo make olddefconfig
grep -E "^CONFIG_(MODULES|MODULE_UNLOAD|FUNCTION_TRACER|DYNAMIC_FTRACE|KPROBES|KALLSYMS|KALLSYMS_ALL)=y" .config
```

`grep` must show seven lines. Then build and install the kernel and boot into it. On the test VM the options were set via `make menuconfig`; the way via `scripts/config` has not been tested separately. The installation script checks the options itself and aborts if they are not met.

Not needed: an initramfs, DKMS, module signatures. This has not been tested with Secure Boot or kernel lockdown.

### Installing

Create a way back first (snapshot of the VM or a backup). Then, in the running target kernel:

```bash
git clone --branch v1.2.1 https://github.com/mthax/abb-linux-agent.git
cd abb-linux-agent
wget -O original.zip 'https://global.synologydownload.com/download/Utility/ActiveBackupBusinessAgent/3.2.4-5568/Linux/x86_64/Synology%20Active%20Backup%20for%20Business%20Agent-3.2.4-5568-x64-deb.zip'
unzip original.zip -d original
sudo bash build-tools/install-gentoo.sh original/install.run
sudo abb-cli -c
```

`install-gentoo.sh` is available from release 1.1.0. The script ends with `[ OK ] Agent 3.2.4-5568 installiert, Dienst läuft` (agent installed, service running). Check:

```bash
lsmod | grep synosnap
cat /sys/module/synosnap/version
sudo cat /proc/synosnap-info
systemctl is-active synology-active-backup-business-linux-service
sudo abb-cli -s
```

- `/sys/module/synosnap/version` shows `0.12.1206`.
- `abb-cli -s` reports `No connection found` before login.
- The kernel log (`sudo dmesg | grep -i -E "synosnap|netlink"`) contains only `loading out-of-tree module taints kernel` and `netlink init`.

### Rebuilding or updating the kernel

The module must match exactly the kernel build the machine is running, even if the version number does not change. If it does not match, a guard prevents it from being loaded ([details](FORK.md#der-wächter)); there is then no backup, but no damage either.

**Automatically:** The installation creates the hook `/etc/kernel/install.d/95-synosnap.install`. If `sys-kernel/installkernel` is built with `USE=systemd`, `make install` invokes it via `kernel-install`, and it builds the module for the new kernel. The usual procedure stays the same:

```bash
cd /usr/src/linux
sudo make -j"$(nproc)"
sudo make modules_install
sudo make install
sudo reboot
```

- Check whether `installkernel` is built this way: `grep -c systemd /var/db/pkg/sys-kernel/installkernel-*/USE` shows `1`.
- The output of `make install` contains `[ OK ] Modul für '<Kernel> <Bauzeile>' abgelegt` (module for this kernel and build line put in place), or, if the kernel is unchanged, `… liegt schon bereit` (already in place) instead. Depending on the configuration, `kernel-install` shows the output of the hooks only with `KERNEL_INSTALL_VERBOSE=1`.
- Check before the reboot: `cat /lib/modules/<Kernel>/extra/synosnap.built-for` shows the version and the build line of the new kernel.
- Check after the reboot: `lsmod | grep synosnap` and `sudo abb-cli -s`.
- Keep to the order: first `make`, then `make install`. If you build again after that, run `make install` again as well.
- If building the module fails, the output contains `synosnap: Modul fuer <Kernel> NICHT gebaut` (module NOT built for this kernel). The kernel is installed anyway and boots, just without backup.

**By hand** (without `kernel-install`, or if the hook did not run):

```bash
sudo /opt/synosnap/install-gentoo.sh --rebuild-module <Kernel>   # before the reboot, for the newly built kernel
sudo /opt/synosnap/install-gentoo.sh --rebuild-module            # after the reboot, for the running kernel
```

How to recognize a missing module after the reboot: `lsmod` does not show `synosnap`, `systemctl --failed` lists `systemd-modules-load.service`, and the kernel log contains `synosnap: Modul ist nicht fuer diesen Kernel gebaut` (module is not built for this kernel).

**New kernel series** (e.g. 7.4 to 7.5): Check beforehand whether the module builds against it and whether the replicated kernel structures are still correct ([Limitations and risks](#limitations-and-risks)). With `make oldconfig`, keep the options from the table.

### New version of this fork

Update the checkout (`git pull`), download the new original if there is a new Synology base, then run the script as for the first installation. The agent's login and logs are preserved. Not while a backup is running; the first backup after that is a full backup, according to Synology.

### Removing

```bash
sudo /opt/synosnap/install-gentoo.sh --uninstall
```

Removes the agent, module, hook, guard and the snapshot data (`.synosnap_data`) on the mounted file systems. Not tested.

### Limitations on Gentoo

- Without an initramfs, the step that takes over the change tracking at boot on Debian is missing. Expect a full backup after every reboot; this has not been tested.
- The compile test does not cover Gentoo. Every self-configured kernel is a case of its own.
- Portage does not know about the installed files; they only go away via `--uninstall`.
- `revdep-rebuild` does not evaluate the RPATH of `abb-cli` and would report it under `Broken orphaned files`, although no library is missing. The script therefore writes a mask to `/etc/revdep-rebuild/60-synology-active-backup` (from release 1.2.1; not yet tested as part of the script). On an older installation, create it by hand: `echo 'SEARCH_DIRS_MASK="/bin/abb-cli /usr/bin/abb-cli"' | sudo tee /etc/revdep-rebuild/60-synology-active-backup`

## Uninstalling

```bash
sudo dpkg -r synology-active-backup-business-linux-service
sudo dpkg -r synosnap
```

On Fedora, use `dnf remove` instead ([Fedora](#removing)), on Gentoo `sudo /opt/synosnap/install-gentoo.sh --uninstall` ([Gentoo](#gentoo)).

If a failed build leaves a remnant in DKMS:

```bash
sudo dkms remove synosnap/0.12.1206 --all
```

## Repository layout

```
build-tools/
  build.sh                  Build script for Debian, Ubuntu and Proxmox
  build-rpm.sh              Build script for Fedora (RPM packages)
  install-gentoo.sh         Installation on Gentoo without dpkg and DKMS, with a hook for kernel updates (work in progress)
  patches/
    variables.sh            File names and versions for the installer
    kernel_packages.sh      Package list of the installer, with a branch for Proxmox
    agent_driver_info.sh    Reinstall the agent if only the module is new
    rpm/                    The same for the RPM installer, plus the notice for Secure Boot
    synosnap/               Sources of the kernel module
      configure-tests/      Tests that detect the capabilities of the target kernel
.gitlab-ci.yml              Compile test in GitLab
.github/workflows/          Compile test in the GitHub mirror
LICENSE                     GPL v2
ANLEITUNG.md                Step by step from zero to a verified backup
FORK.md                     Origin, deviations, versions, upstream synchronization
TODO.md                     Open tasks
changelog.md                Changes
verify_build.sh             Checks an install.run built with build.sh against the checkout and the original
```

## Limitations and risks

- The kernel offers modules no stable interface. Any new kernel version can cause the module to stop building or to work incorrectly. Before a kernel update, add the new kernel to the compile test.
- The module intervenes deeply in the processing of writes, replicates internal kernel structures and calls kernel functions via addresses from `System.map`. No compiler finds errors there; they can freeze the machine or corrupt data.
- Under write load, the module keeps the old data in memory until it has been written to the COW file; there is no upper limit, and it only gives up the snapshot when available memory falls below 5%. If a swap file is located on the backed-up volume, every page swapped out first needs additional memory. A machine that is short on memory can lock up this way during the backup. Derived from the source code and suspected as the explanation for an earlier hang, not confirmed. Remedy: enough memory, or put the swap on a volume that is not backed up.
- If the module does not build against a newly installed kernel, the configuration of the kernel package can fail and `apt` can end with errors.

## Origin and contributors

- Upstream of this fork: [Peppershade/abb-linux-agent](https://github.com/Peppershade/abb-linux-agent). The build method and the adaptations for kernels 6.15 to 7.0 come from there.
- [Árpád Szász](https://github.com/arpadszasz): `TEMP_DIR`, fix for unpacking, DKMS autoinstall from Debian 12 onwards (in the upstream).
- [noidvan](https://github.com/noidvan): cause and fix of the data corruption from kernel 6.17 onwards (in the upstream).
- Synology's `synosnap` module is based on [elastio-snap](https://github.com/Axcient/elastio-snap) (now Axcient), which in turn is based on [dattobd](https://github.com/datto/dattobd) by Datto.

## License

The sources of the kernel module are licensed under the GPL v2 (`GPL-2.0-only`). The changes in this repository are under the same license. The license text is in [LICENSE](LICENSE). The Synology installer and the agent's programs are proprietary and not part of this repository.
