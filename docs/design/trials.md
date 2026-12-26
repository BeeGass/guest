# Trials

> [!IMPORTANT]
> None of these has been done yet. They come before anything else is built, and their results will be on this page.

## To be tried first

Six points decide how the rest is built. Each is tried in a throwaway form, on a Raspberry Pi 5, a Raspberry Pi 4 and a Mac, and everything is deleted again afterwards.

1. **A disk in a file, and one stack with accounts of its own.** Two guests at the same time share a small NixOS base in one packed file and the layers of a Debian image, one of which deletes files of the layer below it. Each sees them with its own accounts, under a disk of its own, and is started by `systemd-nspawn`, on Btrfs and on ext4. A command is started by the container's first process, with its limits and its terminal. A program inside tries to get more space than its disk has, by writing and by reserving it in one call. Then everything is started a second time, with other account numbers, and after a program inside has put links in the place of its folders. This also shows how large an empty disk is and what is written in the background, whether the space of deleted files comes back, how long a start takes, how long it takes to put the disk away, and how much longer a build takes than in an ordinary folder. *If that is more than a fifth:* folders again, with a look at the free space every ten seconds, and calls that reserve space are refused. *If the stack does not work:* another container program, `crun`, which Podman uses.
2. **The network.** With the address filter on it alone, `pasta` reaches the internet and nothing else: not the router, not the host, and nothing through VSOCK or `io_uring`. The code still reaches its own 127.0.0.1, and there is a clear message when 9.9.9.9 does not answer. *If it does not work:* a virtual cable with rules of its own in the firewall, removed with the guest.
3. **Hosts that were not prepared.** A Debian and an Ubuntu 24.04 or newer, as virtual machines on the Raspberry Pi 5. Their kernels have what [a host needs](../hosts.md), and the programs start although there is no `/nix`. The container stays in the group that the host's systemd has made for it, with its limits, and when it has ended, no mount and no attached disk is left. The unit cleans up after the power was cut in the middle, and nothing is left. Since 24.04, Ubuntu takes from programs without root the very right with which `pasta` locks itself in (*theirs*). If that stops it, the helper, which is root, prepares this for it. *If it does not work:* `guest` has to be installed on such a host.
4. **Nix inside.** It knows the packages of the base, adds one, still has it after a second start, and builds a plan that came from another machine in its own sandbox. While a service is running, it takes in a package that was handed in from the host's store. *If only the sandbox does not work:* without it, because the container is one already.
5. **A kernel of its own.** `crosvm` runs on both, without root. Its source supports their interrupt controller (GICv2), which not all such programs do. It uses the base and the disk of a guest as its disks, also on the Raspberry Pi 5, where the kernel outside has pages of 16 KB and the one inside of 4 KB, with the very same packed file. Space that is free again on its disk is given back to the host. Its network goes through `passt`, whose manual names only QEMU so far (*theirs*), with the address filter on it and without a new device or rule on the host. Memory that is no longer needed goes back while it runs. *If only `passt` does not work:* a network device inside the guest's own network, which the host does not see. *If `crosvm` does not:* QEMU, fetched when it is needed.
6. **The Mac.** It runs guests in a Linux machine of [Lima](https://github.com/lima-vm/lima), and nothing of that stays. *If it does not work:* a Mac only starts guests.

## What has to be true at the end

`guest check` repeats the rows marked with a star in about a minute, on any host. It uses two guests of the same folder at the same time, one that stays and one with `--once`, because the end of one must take nothing from the other.

| Measure | Target |
| --- | --- |
| Time from the command to the first output, connection open, nothing to install | 1 s on a Raspberry Pi 5, 2 s on a Raspberry Pi 4 |
| A build on the disk of a guest | At most a fifth longer than in an ordinary folder of the same host |
| What is left after `guest done` * | No file, process, disk, mount, unit, network, link or package more than before, also after 20 guests in a row and after a program that crashed |
| What a hostile sample reaches * | None of: a file outside, the login's own secrets, the services on the host, the router (also by its public address), another machine in the host's network, a virtual machine, Nix's service, `sudo`. The same at a second start, after it has put links in the place of its folders |
| What a program gets that wants the whole disk * | "No space left on device" when the disk of its guest is full (a small one in this test), whether it writes or reserves the space in one call. Outside, no more than that is missing |
| What the host's services notice | One of them still answers within 1 s while a guest uses all it may get. No alarm, also after half an hour on all cores, and with guests that have filled their disks and stay |
| What a project has to add | Nothing, for each of a Python, a Rust, a Node, a Lean and a C project, and for one that asks Git for its version |
| What stays | A guest is there with everything installed after a week and after a restart. A run goes on without a connection, and `guest logs` shows all of its output |
| What leaves by itself | With `--once` nothing is left ten seconds after the result has arrived, and with `--for` ten minutes after the time |
| Power cuts and ended programs | The helper is ended after every one of its steps, and the host once in the middle of each part. Every claim of the models holds afterwards |
| Edits made there | None is deleted before it is on your machine, except a week after the guest has left, and `guest list` names it until then |
| Any machine | All of this from a Mac to both Raspberry Pis, from one of them to the other, on one itself, on a Debian and an Ubuntu that were not prepared, and in the Mac's Linux machine |

Each promise in [Reach](reach.md) and [Removal](removal.md) gets a test that fails when the promise is taken away, for example without the address filter.

## Order of work

Everything here belongs to the job. The order only says what comes first, so that each step can be used and tested.

1. The six trials, and their results on this page.
2. Files, plain runs, removal, and the check that nothing is left.
3. Several hosts, results, `guest logs`, `--keep-running`, ports, edits that come back, `--once` and `--for`.
4. Hosts that were not prepared, and the Mac.
5. `--on`.
6. `--service`.
7. Flakes and `--checks`.
8. `--own-kernel`.
9. The measures above, with their numbers in the README.
