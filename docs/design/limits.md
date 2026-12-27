# Place and limits

> [!NOTE]
> This is how guests will work. Version 0.1.0 does none of it yet.

A guest must not disturb the host, and guests must not disturb each other. These are the limits, and why they are where they are. `guest ask` computes the ones for disk and memory for any host [today](../commands.md#guest-ask).

## Where things are

`/var/lib/guest/`, which only root can enter, holds a folder per guest with a small record and its disk, the images, results and edits that are not on your machine yet, and the rubbish. On the disk of a guest are the project, `home/` for downloads, and everything that was changed or installed on top of the base. Network, ports, variables and the list of started runs are in `/run/guest/`, which is gone after a restart.

## The disk of one guest

It can grow to a tenth of the host's disk, and to 5 GB on hosts where a tenth is less: 99 GB on a Raspberry Pi 5 with a disk of 1 TB, 24 GB on a Raspberry Pi 4 with a memory card of 256 GB. If less than that is left below 80% of the host's disk, it gets what is left, as long as that is 5 GB or more, and one line says so. `--disk` makes it larger, also later, when nothing runs in it.

The file takes only the space that is used, and the space of deleted files is given back when the disk is put away. When it is full, the program inside is told so, as on any full disk, and nothing else on the host notices, not even when a program reserves all the space there is.

For a new, sparse file whose contents are known to be zero, the [disk trial](trials.md#space-and-recovery) used a 64 MiB journal and `assume_storage_prezeroed=1`. The empty 99 GiB disk on the Pi 5 took 5,308 KiB, compared with 70,840 KiB with the same journal and ordinary initialisation (*measured*). The test sizes here are binary units. The limits that `guest ask` prints use decimal GB.

## The disks of all guests

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../figures/disk-dark.svg">
  <img alt="How full a disk of 242 GB gets. When every guest counts as full from its first command on, seven guests run and the eighth waits, at 74% of the disk. When only what is written counts, the tenth guest fills the disk." src="../figures/disk-light.svg">
</picture>

Before a run begins, every guest in which something runs is counted as if its disk were full, and an image that is being downloaded as if it were as large as it may get. The run begins only if all of that, together with everything else on the host's disk, stays below 80% of it. So guests never fill it beyond that, however many there are, whatever they write and however fast, and only the host itself can. A host that needs half of its disk for itself has room for three guests at once. Counting only what guests have written so far is not enough: any number of runs can begin while their disks are still empty, and then fill them, without any bound. All three are proven in [`Disk.lean`](../../proofs/Disk.lean).

Guests stay, and so does what is on their disks, so there is a second limit: when all of them together hold more than a quarter of the host's disk, no run begins either. The message then names the guests that could leave, with their size and when they were last used.

The disk of the host is looked at every ten seconds. If it gets 80% full because the host itself writes, all runs are ended. Of the output of a run, 100 MB are kept.

## Writing to the disk

Where a host starts from a memory card, guests share a configurable write limit of 12 MB/s. With a container writing as fast as it could through a disk in a file, the Pi 4's card recorded 11,614 KiB/s over 20 seconds (*measured*). The design uses `--suppress-sync` to avoid waiting for a disk flush on each request from a program inside.

Damage from a power cut is dealt with once and for the whole guest: its disk carries a mark as long as it is attached. If the mark is still there at the next use, the guest gets a new disk, and everything that was installed or built is made again. The mark is read before the disk is attached, because attaching a disk repairs it and takes the mark away.

Nothing ever flushes the whole disk of the host, only single files of our own. On a prepared host that happens at five points, and at no other:

1. before a downloaded image gets its name,
2. when the disk of a guest is attached,
3. when it is put away,
4. when a removal has copied out edits,
5. before it says that nothing is left.

Each of them is necessary (*proven*). A command waits only for the second, and that is only for the mark, which ext4 writes by itself before the disk can be used, and takes away only when everything else has been written (*theirs*, the source of Linux 6.18). On a Raspberry Pi 4 with a memory card a flush of one small file takes 1.4 ms, and 3 ms while another program writes (*measured*). On hosts that were not prepared there are two more, when the unit that cleans up comes and when it goes.

## Memory, processor, heat

- **Memory.** All guests on a host together get half of it, and no swap. Every run carries that limit itself, so that Node and Java, which look for one, adapt to it. A run that wants more is ended, and the result says that it was the memory. There is no softer limit below the hard one, because with it a service that leaks hung for 57 seconds before it was restarted, and without it for 8 (*measured*).
- **Processor.** Guests only get what the host's services leave.
- **Heat.** While the host is at 72 °C or more, guests lose an eighth of the processor every ten seconds, and they get it back in the same steps when it has cooled down. So after 80 seconds at the latest nothing of them runs any more (*expected*). A Raspberry Pi 4 on all four cores needs three minutes to get to 75 °C (*measured*). The result says when this happened, and the temperature can be set.
- **Tools that prepared hosts keep ready.** The [trial base](trials.md#machines-and-method) included `uv`, Python, `rustup`, Node with `pnpm`, a C compiler, `make`, `cmake`, `git`, `curl` and the trial tools. It took 1,489 MiB unpacked and 680 MB packed (*measured*). The base is part of the declared system. A Rust toolchain, Go, Lean and other tools are fetched when a project needs them and go with the guest.
- **Versions.** When a project asks for another version than the one that is there, the language's own version manager downloads it into the guest: `uv` for Python, `rustup`, `elan` for Lean, `fnm` for Node, and Go does it by itself.
