# The design

> [!NOTE]
> These pages describe how guests will work. Version 0.1.0 only looks and changes nothing. What is marked as proven is the plan, not a finished program.

## Intent

Code often has to run on another machine than the one it was written on: another processor, another Linux, a server with more memory. It should go there, be tested and then be gone, and it should be certain that it is gone. `guest` does this with one command, between any two machines: from a laptop to a Raspberry Pi, from one server to another, to a rented one that has never seen it, or on the machine itself. A machine stays what its owner made it, and nothing that was only tried there becomes part of it.

Good projects solve parts of this already. For this one job `guest` has to be at least as good as each of them at what it does best. The [comparison](comparison.md) goes through them one by one.

## Goals

- One command from the project folder to a result from one or several hosts. Nothing has to be added to the project, and on an ordinary Linux nothing has to be installed.
- It works the same between any two machines.
- A guest stays as long as it is wanted, so one can go back into it. That it leaves by itself is chosen when it is made.
- When a guest has left, nothing of it is there, and the host checks that and says so. There is one exception, which is named: edits made there that are not on your machine yet, for a week at most. The host's own log keeps its usual lines about logins, disks and units, without the command.
- Code in a guest cannot read the host's secrets, reach its services or the network around it, or become root.
- The host's own services do not notice a test, however badly it behaves.
- A lost connection loses no result, and neither sending files nor removing a guest loses an edit. After a power cut no command starts twice, and what is already on your machine stays. Only what had not reached the disk there is gone, as on any machine.
- The same command covers an ordinary project, another Linux, a NixOS service and a kernel of its own.

## Not a goal

- Keeping something running for good. That is a service.
- A home for coding agents with accounts and logins.
- Projects made of several Docker containers.
- Programs for macOS or Windows. A Mac runs Linux programs in a guest.
- Keeping the rest of the host tidy. For that there is [impermanence](https://github.com/nix-community/impermanence), which fits well with this.

## What would make it a failure

- Something stays behind and nobody knows.
- A test slows down or stops one of the host's services.
- It is more trouble than copying the folder by hand.
- An edit is deleted silently.

## Three choices that shape everything

### How to run it

1. **With the containers of systemd (chosen).** `systemd-nspawn` is one program without a service, every Linux with systemd can run it, and limits and address filters come from systemd as well. The cost is more code of our own.
2. **With Docker or Podman over SSH.** Well known, and either runs any Linux. Either has to be installed on every host. Docker adds a service that equals root. Both keep images and caches until somebody cleans up, and neither keeps a container away from the network around the host by itself. The program with which Podman passes connections on without touching the firewall works only without root (*theirs*), and without root the limits on addresses and writes cannot be set.
3. **With Incus.** Less code. It adds a service that runs all the time, needs changes to the firewall, gives every container its own copy of all packages, and whoever may use it is root on the host.
4. **By extending [nixcage](https://github.com/hamidr/nixcage).** The closest relative, but it only knows its own machine, needs a flake for the tools and keeps a home folder on purpose. Little of it would remain.
5. **With each project for what it is best at.** Eleven tools with eleven ways to clean up, which is the problem this is meant to solve.

### Where the packages of a guest go

1. **Into the host's own store, and out again at the end.** Every package would be there once. It takes five rules to leave nothing and to take nothing away from the system or another guest, and two of the five depend on details inside Nix (*proven*, [`OneStore.tla`](../../models/OneStore.tla)).
2. **Into a store of the guest's own, with the host's packages shown in it one by one.** Some 600 packages would be mounted inside a folder that the code can write to, so a link planted there could lead root somewhere else at the next start. And the Nix inside keeps a list of its packages, on which the host's would be missing, so it would take them for rubbish and try to replace them.
3. **Into a store of the guest's own, stacked on a base in one piece (chosen).** The base is a single package with everything a container begins with. Every guest sees the same one, read-only. What is missing goes on top of it, onto the disk of the guest, and goes with it. The host's store is only ever read. Two guests that lack the same package both fetch it, which costs disk space, and nothing else.

### Where the files of a guest go

1. **Into folders, whose content is counted.** The kernel does count what a group writes, but that says little about the space it takes. One call (`fallocate`) reserves all the space there is and writes next to nothing, and what still waits in memory is not counted yet. Looking more often is no help against something that happens in a single call.
2. **Into folders, with limits set by the file system (quotas).** Btrfs, XFS and ext4 each have their own kind, some others have none, and on ext4 it can only be switched on while the disk is not in use (*theirs*). On a machine that is already running, that is no way.
3. **Onto a disk of its own for every guest (chosen).** It is one file with a file system in it, always ext4, whatever the host itself uses. The kernel holds the code to its size, however it goes about it, and tells it that the disk is full, as on any machine. To flush the disk is to flush one file, to remove it is to delete one, and a virtual machine can use it as it is.

What the third way costs: a write passes two file systems instead of one. Small pieces written directly to a fast server disk get 223 MiB/s this way instead of 399, and 274 instead of 1,246 when many are written at once (*theirs*). A build is different, because nothing in a guest waits for the disk: a kernel whose source was read through such a file took 154 s to build, against 156 s without it (*theirs*). What it costs on a Raspberry Pi is measured in the [first trial](trials.md).

## The rest of it

| Page | Question |
| --- | --- |
| [A run](run.md) | What happens between the command and its result? Why does it never start twice, and why is no edit lost? |
| [Reach](reach.md) | What can code in a guest read and connect to, and what keeps it there? |
| [Limits](limits.md) | How much disk, memory and processor does it get? |
| [Removal](removal.md) | Why is nothing left, and how does the host know? |
| [Bases](bases.md) | Another Linux, a NixOS service, a flake, a kernel of its own |
| [Results](results.md) | What comes back: output, ports, files, edits |
| [Comparison](comparison.md) | How do other projects do it, and what has this to beat? |
| [Decisions](decisions.md) | What was decided, what was turned down, and what is still open? |
| [Trials](trials.md) | What has to be tried before it is built, and what has to be true at the end? |
| [Sources](sources.md) | Where do the facts come from? |
