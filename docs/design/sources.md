# Sources

Where the facts come from that are marked as *theirs*. Read between 24 and 26 December 2026.

## Projects

The ones in the [comparison](comparison.md), and [flong's design notes](https://github.com/danielbodart/flong/blob/aa9d88a72835ab0f9c6404fa2ffa4135f93c2a2e/DESIGN.md) for `pasta`, name resolution, planted links and removal.

## systemd

Version 262: [systemd-nspawn](https://github.com/systemd/systemd/blob/v262/man/systemd-nspawn.xml), [its source](https://github.com/systemd/systemd/blob/v262/src/nspawn/nspawn.c), [the system calls it allows](https://github.com/systemd/systemd/blob/v262/src/nspawn/nspawn-seccomp.c), [the address filter and other limits](https://github.com/systemd/systemd/blob/v262/man/systemd.resource-control.xml), and [the kinds of connection](https://github.com/systemd/systemd/blob/v262/man/systemd.exec.xml). Also [which account numbers are for what](https://systemd.io/UIDS-GIDS/).

## Linux

- [Stacked folders](https://docs.kernel.org/filesystems/overlayfs.html), [groups and what they count](https://docs.kernel.org/admin-guide/cgroup-v2.html), and [reserving space](https://man7.org/linux/man-pages/man2/fallocate.2.html).
- [The time of a file](https://docs.kernel.org/filesystems/multigrain-ts.html), and [a clock that is set](https://man7.org/linux/man-pages/man2/timerfd_create.2.html).
- [Who has a file open](https://man7.org/linux/man-pages/man2/F_GETLEASE.2const.html) (`F_SETLEASE`), and [who gets an answer](https://github.com/torvalds/linux/blob/v6.18/fs/locks.c).
- [The source of VSOCK](https://github.com/torvalds/linux/blob/v6.18/net/vmw_vsock/af_vsock.c).
- [Linux 5.19 can give other owners to stacked layers](https://www.phoronix.com/news/OverlayFS-IDMAPPED-Layers), [the patches for it](https://lore.kernel.org/all/20220330113824.3vbjsi4zxsoh5nfx@wittgenstein/t/), and [those for doing the same to the finished stack](https://lore.kernel.org/all/20260615-work-idmapped-overlayfs-v1-0-7381632aa402@kernel.org/), which came with [Linux 7.3](https://kernelnewbies.org/Linux_7.3).

## Disks in files

- [The manual](https://man7.org/linux/man-pages/man4/loop.4.html) and [the source](https://github.com/torvalds/linux/blob/v6.18/drivers/block/loop.c) of files that are used as disks.
- [When ext4 sets and clears its mark](https://github.com/torvalds/linux/blob/v6.18/fs/ext4/super.c), [what happens while a disk is detached](https://github.com/torvalds/linux/blob/v6.18/fs/super.c), and [when ext4 can switch on quotas](https://github.com/tytso/e2fsprogs/blob/v1.47.4/misc/tune2fs.c).
- [Packed read-only folders](https://docs.kernel.org/filesystems/erofs.html), and [containerd's use of both](https://github.com/containerd/containerd/blob/main/docs/snapshotters/erofs.md), with [blocks of 4 KB on every machine](https://github.com/containerd/containerd/pull/13624).
- What they cost when [small pieces are written](https://www.mail-archive.com/dm-devel@lists.linux.dev/msg05830.html) and when [a kernel is built from one](https://www.cncf.io/blog/2022/11/15/the-evolution-of-the-nydus-image-acceleration/).
- [Btrfs quotas](https://btrfs.readthedocs.io/en/latest/btrfs-quota.html).

## Kernels of common systems

[Debian](https://salsa.debian.org/kernel-team/linux/-/blob/debian/6.12/trixie/debian/config/config), [Fedora](https://src.fedoraproject.org/rpms/kernel/blob/rawhide/f/kernel-aarch64-fedora.config), [Arch](https://gitlab.archlinux.org/archlinux/packaging/packages/linux/-/blob/main/config.x86_64), [Raspberry Pi OS](https://github.com/raspberrypi/linux/blob/rpi-6.12.y/arch/arm64/configs/bcm2712_defconfig), [Ubuntu 24.04](https://packages.ubuntu.com/noble/linux-buildinfo-6.8.0-31-generic) (the file `config` in this package), and [Ubuntu 24.04's rule for programs without root](https://discourse.ubuntu.com/t/ubuntu-24-04-lts-noble-numbat-release-notes/39890).

## Network

- [pasta's manual](https://passt.top/builds/latest/web/passt.1.html), [how it locks itself in](https://passt.top/passt/plain/isolation.c), and [Podman's network options](https://github.com/containers/podman/blob/main/docs/source/markdown/options/network.md).
- [The register of special addresses](https://www.iana.org/assignments/iana-ipv4-special-registry), [Microsoft's address for its servers](https://learn.microsoft.com/en-us/azure/virtual-network/what-is-ip-address-168-63-129-16), and [what containers could read there](https://cloud.google.com/blog/topics/threat-intelligence/escalating-privileges-azure-kubernetes-services).
- [What Docker forbids](https://docs.docker.com/engine/security/seccomp/), including `io_uring`.

## Nix and Python

- [A store in another place](https://github.com/NixOS/nix/blob/2.34.0/src/nix/run.cc), and [a package that contains a store of its own](https://github.com/NixOS/nix/blob/2.34.0/doc/manual/source/language/advanced-attributes.md) (`unsafeDiscardReferences`).
- [Building on another machine without copying back](https://discourse.nixos.org/t/remote-build-with-output-on-remote/77427), in the NixOS forum.
- [When Python takes a compiled file for old](https://docs.python.org/3/reference/import.html).

## Virtual machines

- [Firecracker's support for GICv2](https://github.com/firecracker-microvm/firecracker/pull/1235) and [crosvm's](https://github.com/google/crosvm/blob/main/devices/src/irqchip/kvm/aarch64.rs), which older Raspberry Pis need, and [how crosvm is given a network from outside](https://github.com/google/crosvm/blob/main/docs/book/src/devices/vhost_user.md).
- [Lima](https://github.com/lima-vm/lima), for Linux on a Mac. [Apple's own containers](https://github.com/apple/container) were considered. Every one of them is a virtual machine of its own.
- [Small virtual machines for untrusted agents](https://michael.stapelberg.ch/posts/2026-02-01-coding-agent-microvm-nix/), the case where a kernel of one's own is worth its cost.
