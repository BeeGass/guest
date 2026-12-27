# Decisions

What was decided, what was turned down, and what is still open. Each of these can be argued with: [open an issue](https://github.com/BeeGass/guest/issues) and say what it would break or make better.

## Made

- **A guest does not end with its code.** That it leaves by itself is chosen when it is made.
- **It works between any two machines**, not only from a laptop to a small server.
- **The design follows what can be proven and checked** with Lean and TLA+.
- **Containers for every ordinary run**, a virtual machine only when asked for. A small host has 4 GB of memory, and the code is one's own.
- **systemd for containers** instead of Podman or Incus.
- **A disk of its own for every guest**, one file with ext4 in it, instead of folders on the host's disk.
- **`sudo` on the host.** Without root there is no limit on addresses and writes, and code that breaks out would be the login's own account.
- **The limits**: half of the memory, a tenth of the disk for one guest and a quarter for all that stay, no time limit.
- **No guest is removed because the disk is full.** New runs wait instead, and somebody chooses who leaves.
- **Prepared hosts keep a packed base.** The [trial base](trials.md#machines-and-method) took 680 MB, shared across guests.
- **Edits that are not on your machine yet are kept for a week.** The other choice would be to delete them on time, and to lose an afternoon's work when the laptop was closed too early.
- **Names come from 9.9.9.9.** Another public server can be set per host, or for one run with `--dns`.
- **No hardware is offered unless the host names it.** On a Raspberry Pi 5, for example, one of the devices is the chip it starts from, and after a wrong write to it the machine has to be repaired with a memory card.
- **The next free port** on your machine when one is taken, instead of an error.

## Turned down

Four reviews went through the design. Most of what they suggested is in it. These points are not, for these reasons:

- **A softer memory limit below the hard one** (`MemoryHigh`). It was *measured* on a Raspberry Pi with a program that leaks: with it a service hung for 57 seconds before it was restarted, without it for 8.
- **Counting what a guest writes more carefully**: adding what waits in memory, and counting again when the free space drops. This makes the gap smaller and does not close it. One call can take all the free space between two looks, and compression, the file system's own records and the number of files stay out of the count. The disk of a guest needs no count.
- **Btrfs quotas.** The manual advises against the usual kind when snapshots come and go. A second, simpler kind would work there, but not on other file systems. A disk per guest works on all of them.
- **One and the same time for all files of a transfer.** Then a generated file that is out of date here passes for up to date there, seven steps into the model. Keeping the order costs no more waiting.
- **A new starting point for open shells after every command.** Then an edit that was made in such a shell while the command ran passes for the work of the command and is replaced. Whether the shell did anything tells the two apart.
- **Stopping the shells for a whole look at the files.** Two readings of their clocks do the same (*proven*), and a program that somebody keeps running does not stall.
- **Folders shared with a virtual machine** (`virtio-fs`). Disks need no further program on the host and no agreement about accounts and page sizes.
- **Giving other accounts to the finished stack of layers** (`--private-users-ownership=map`). The kernel can only do that since Linux 7.3 (*theirs*). Doing it for each layer works since 5.19 and shows the same (*proven*).
- **The address filter on everything in a guest.** It would cut the code off from its own 127.0.0.1.
- **One more flush after the disk of a guest is attached.** ext4 writes its mark and waits for it before the disk can be used, and the file below it is flushed with that (*theirs*, the source of Linux 6.18).
- **Giving back space while the guest runs** (`discard`). A guest counts as full while it runs, so nobody could use the space, and every deletion would mean work for the disk of the host. It is given back when the disk is put away.
- **A second way for file systems that cannot exchange two files**, such as network drives. It is not needed: files change places on the disk of the guest, which is always ext4.
- **Deleting unused images and what `--once` left when the disk gets full.** There is nothing of the kind: an image goes with its last guest, and `--once` leaves nothing.
- **Waiting until the clock has passed every time found in a guest.** One file with a date in the future would then block it for good. That the clock was set back is noticed directly.
- **Reading a file twice to see whether somebody is still writing it.** A program can have it open and write much later. The kernel knows whether it does.

## What the trials settled

- **Keep the disk in a file.** In the [build comparison](trials.md#build-time), the time on each Pi was within 2.1% of the folder time. A fixed size also bounds a program that reserves space in one call.
- **Keep Nix's own sandbox.** The prototype had to mount a separate view of `/proc` inside the container. With that in place, [a build with fallback disabled](trials.md#4-nix-in-a-container) ran on all five systems.
- **Bring the tools to an ordinary Linux host.** [Debian and Ubuntu](trials.md#3-linux-without-preparation) ran the containers and recovered after power cuts. On Ubuntu the helper had to prepare the network namespace first.
- **Offer a separate kernel on request.** Both Pis ran the same packed base with `crosvm`. The [extra time on the Pi 4](trials.md#5-a-kernel-of-its-own) matters even before sending a project. The network helper must pass a full download check with its filters in place.

## Open

- **Isolation.** Review the additional process mount, and repeat the complete blocked-address test with the newer virtual machine network helper on both Pis.
- **Automatic removal.** Check that the downloader keeps its cache with the guest and that every expected exit is quiet on a host that reports failed units. Repeat the [removal tests](trials.md#what-has-to-be-true-at-the-end) without manual intervention.
- **Left to whoever builds it**: the form of the protocol, how free account numbers are found, how guests go together with a job scheduler such as Slurm, and the wording of messages.
