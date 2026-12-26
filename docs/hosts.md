# Get a host ready

A host is a Linux machine that you can reach with SSH. This page is about the few things that it has to have. Everything else will come along with the first guest and leave with the last.

## 1. Ask it

```console
$ guest ask me@old.example
me@old.example  cannot have guests yet
                Linux 5.10.0-28-amd64, Debian GNU/Linux 11 (bullseye), x86_64
                missing  Linux 5.19 or newer, for layers with accounts of their own
                missing  room: 5 GB for a guest, with the disk still below 80%
                disk     39 GB, 32 GB used
                memory   2.0 GB for all guests together
                kernel   shared with every guest
```

## 2. Add what is missing

| Missing | What to do |
| --- | --- |
| Linux | A Mac cannot be a host by itself yet. It will run guests in a small Linux machine |
| Linux 5.19 or newer | Update the system. Debian has it since version 12, Ubuntu since 22.10 |
| Linux 6.8 or newer, because of larger pages | On a Raspberry Pi 5, update the system, or take the kernel with small pages: `kernel=kernel8.img` in `/boot/firmware/config.txt`, and restart |
| systemd | Systems without it, such as Alpine and Void, cannot be hosts |
| `sudo` | Install it and allow your account to use it, or log in as root |
| Separate accounts | `sudo sysctl user.max_user_namespaces=15000`, and the same line without `sudo sysctl` in a file such as `/etc/sysctl.d/90-guest.conf`, so that it stays after a restart |
| Limits for memory | On Raspberry Pi OS, add `cgroup_enable=memory` to the one line in `/boot/firmware/cmdline.txt`, and restart |
| Other limits | Old systems use version 1 of cgroups. Add `systemd.unified_cgroup_hierarchy=1` to the command line of the kernel, and restart |
| `loop`, `erofs` or `overlay` | Restart, if the kernel was updated since the last start: the modules of the old one are gone then. Otherwise install the ordinary kernel of the distribution instead of a cut-down one |
| Room | Free some of the disk under `/var/lib`, until 5 GB fit below 80% of it |

## 3. Ask again

`guest ask` ends with 0 when the machine is ready. It cannot see whether your account may use `sudo`, so try `sudo true` there once. In a script:

```bash
guest ask me@old.example && echo ready
```

## What a host needs, and why

| Needed | Why |
| --- | --- |
| Linux 5.19, of July 2022 | Each layer of a guest gets accounts of its own when it is mounted, and since then the kernel can stack such layers |
| Linux 6.8 with pages of more than 4 KB | Packed folders have blocks of 4 KB, so that every kernel can read the same file. Before that version, a kernel with larger pages cannot read them when they are compressed |
| systemd | It runs the containers, and holds their limits and address filters |
| `sudo` | Without root there is no limit on addresses and writes. The part that is root is small, and [never opens a file of a guest](design/reach.md#eight-rules) |
| Separate accounts (`user.max_user_namespaces`) | Root in a guest is nobody outside |
| Limits for groups of processes (cgroup v2) | They hold a guest to its share of the machine |
| `loop`, `erofs`, `overlay` | The disk of a guest is a file, its base is a packed folder, and the two are stacked |
| 5 GB on a local disk, below 80% of it | A guest gets a tenth of the disk, or what is left if that is less. With less than 5 GB, most projects could not even be built. Any file system will do |

The kernels of Debian 12 and 13, Ubuntu 24.04, Fedora, Arch and Raspberry Pi OS have what is needed (*theirs*). On Raspberry Pi OS the limit for memory has to be switched on first, as above. NixOS and Ubuntu 26.04 have everything (*measured*). Whether it also works together on a Debian and an Ubuntu is what the [third trial](design/trials.md) is for.

What will come along by itself: the helper, which is one file for ARM or x86 and always has the same version as the `guest` on your machine, and the programs that it uses for containers, their network and their disks. Where they are missing, a Nix in one file of 17 to 19 MB fetches them from the public cache, 65 to 66 MB with checked signatures (*measured*). The machine does not get a `/nix` from this. All of it will be in `/var/lib/guest`, except for one systemd unit in `/etc/systemd/system` that cleans up when the machine starts.
