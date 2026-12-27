# Nothing is left

> [!NOTE]
> This is how guests will work. Version 0.1.0 does none of it yet.

Everything that belongs to a guest carries its number: its folder with its disk, its group, network, link and list of runs. So the host itself can be asked at any time what belongs to it, and there is no list of guests that could be wrong or lost.

`guest done`, the clock and the start of the host all run the same removal:

1. End its group: every process of the guest, its network, and helpers that still wait for it.
2. Copy out the edits that are not on your machine yet, if there are any. For this the container is started once more with nothing in it but the copy of the helper, because the one outside [opens no file of a guest](reach.md#eight-rules). A guest with a kernel of its own gets a small virtual machine for it instead, with a time limit, because the host never reads a disk that another kernel has written.
3. Move its folder, with its disk in it, to the rubbish, in one step. From here on the guest does not exist.
4. Take away its link, and the images that no other guest uses.
5. Delete the rubbish, wait until the host's disk has it, and check.

Only once the edits are safe and the disk is to be discarded may the helper drop pending writes. A normal stop flushes them so that the guest can return. On a Pi 4 after about 800 MB of writes, discarding took 589 ms and a normal stop took 3,919 ms (*measured*). [Space and recovery](trials.md#space-and-recovery).

Other guests wait only during the third and the fourth step, which are a few renames. After a power cut at any point, either the guest is still there as a whole and can be removed again, or the host finishes the removal when it starts, before a new guest can come. Nothing is taken from others, in whatever order the disk gets the changes (*proven*, on a prepared host for any number of guests and images, [`Guests.lean`](../../proofs/Guests.lean), and on others for two guests, [`Life.tla`](../../models/Life.tla)). At the end the host says what it checked:

```text
pi5  removed 412 MB
     nothing is left: no process, file, disk, mount, network, unit or link
```

If something cannot be removed, it is named, and the exit code is 1.

## Where remains would hide

| Where | What is done |
| --- | --- |
| The host's package store | It is only read. One link in Nix's folder protects the base of a guest and what is being copied for a service, and goes with the guest |
| Images | An image goes with the last guest that uses it. The downloader gets a private cache under the same folder. The [trials](trials.md#what-cleanup-found) found a second cache outside it when the downloader used its defaults |
| Files that are used as disks | The kernel keeps such a file attached until the last process that uses it has ended. The check asks the kernel whether any file in `/var/lib/guest` is still attached |
| Snapshots | On Btrfs, `/var/lib/guest` is a subvolume of its own, which snapshots of the system leave out |
| The journal | Output never goes there. It shows that guest `3f9a2c` came and left, without the command. When a program crashes or runs out of memory, the kernel adds its name, and when a disk is attached or put away, a line that says so |
| The login | SSH and `sudo` write the lines that they write for every login: who came when, and that the helper was started, without the command. This is the host's own record, and it stays |
| Crash files | Many systems keep the memory of a program that crashes, and write its command line and variables to the journal, also for containers. That is switched off for everything in a guest |
| Programs that detach themselves | No process can leave the group of its guest, and the group is ended as a whole |
| Failed units | The helper records the command's status separately and declares the expected exits and signals to systemd. It waits for systemd to forget the unit before reusing the name. Collecting the unit alone still raised alarms in the trials |
| A host that was not prepared | The last guest takes the programs, the folder and the unit that cleans up with it, and systemd is told that the unit is gone. The lock goes too, so whoever waited for it makes sure that its file is still in place, and begins again if not. On a Mac it is the small Linux machine and its downloaded image that go |

Apart from these lines in the host's own log there is one exception, and it is never silent: edits made there that are not on your machine yet. The removal keeps these files, and nothing else, for a week. `guest list` names them, and the next `guest` in the project fetches them.
