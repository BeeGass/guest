# Bases

> [!NOTE]
> This is how guests will work. Version 0.1.0 does none of it yet.

A guest starts from a base, which it shares with others and cannot change. It is a small NixOS or the image of another Linux. This page has four ways to use them, and a kernel of its own as a fifth.

## An ordinary project

A small NixOS with common tools, in one packed file, and with a loader for programs that were built for other Linux systems (`nix-ld`), because the version managers download such programs. What a project needs is read from its files: `pyproject.toml` or `uv.lock`, `Cargo.toml`, `package.json`, `lean-toolchain`, `go.mod`, `CMakeLists.txt`, `Makefile`. On a host that was not prepared, the base is put together from the public cache and treated like an image: it is there once, never changes, and goes with its last guest.

## Another Linux

`--on debian:13` takes an image from Docker's public registry or any other one, downloaded by `skopeo` and checked by its hashes. Each of its layers becomes one packed, read-only file (`erofs`). The packer reads the layer as it arrives, so that it is never unpacked on the host's disk, and it translates the marks with which a layer says that a file below it is gone.

The packer uses LZ4 and 4,096-byte blocks. Otherwise it takes the size of the host's memory pages, which is 16 KiB on the Raspberry Pi 5 we used, and a kernel with smaller pages could fail to read the file. A kernel with larger pages reads small, compressed blocks since Linux 6.8 (*theirs*). The [same packed file](trials.md#5-a-kernel-of-its-own) worked on both Pis and with 4 KiB pages inside both virtual machines (*measured*).

Under the layers of the image lies the store of the base, so that `uv`, `rustup` and Node are there too, behind the system's own programs. A compiler always comes from that Linux, because one from Nix would produce programs for Nix. Alpine has another C library, so there all tools come from Alpine itself.

## A NixOS service

`--service ./notes.nix` takes a file with a NixOS module and really starts the service in it. Your machine works out the system for the other one, so most packages are already there, in the base or in the host's store. The helper reads from that store exactly the packages on the list that came from your machine, and hands those that the base lacks into the container, where they take their space on the disk of the guest. The container starts like a machine, reports services that failed, and opens the ports on your machine. After an edit, `guest again` brings the running one up to date: new packages take the same way, through the running container, because nothing may be changed below a stack in use.

## A flake

If the project has one, its `devShells.default` provides the tools. `--checks` builds its `checks` in Nix's own sandbox, inside the container. Your machine works out what is needed and sends the plan through the open connection, because Nix would open one of its own. Where that does not work, because the flake builds something while it is being read or because there is no Nix on your machine, the host works it out.

An ordinary container uses its own store directly, with `NIX_REMOTE` unset. For the [sandboxed build](trials.md#4-nix-in-a-container) its first process mounted a second view of `/proc` inside the container. The build could then set up its own process list. A service that runs a Nix daemon uses its own socket.

## A kernel of its own

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../figures/measured-dark.svg">
  <img alt="Median prototype container start times offline and with networking were 150.5 and 154 ms on the Pi 5, 545 and 588 ms on the Pi 4. Earlier measurements compare VM tools (1,614 and 108 MB), Git data (81 and 14 MB) and service restarts (57 and 8 seconds)." src="../figures/measured-light.svg">
</picture>

`--own-kernel` runs the same base and commands in a small virtual machine, with `crosvm` and without root. This is the strongest wall there is, and it costs memory and a slower start, so it has to be asked for.

The base and the disk of the guest are its disks, so no folder has to be shared with it, and the two kernels do not have to agree on anything. Its own uses memory pages of 4 KB. That of a Raspberry Pi 5 uses 16 KB, which some programs cannot handle. When a run fails with the message that is typical for it, the result suggests this option.

The helper passes in the time at boot so the machine can check certificates. It supplies one read-only disk per packed file and a separate writable disk. A private serial line carries commands, input and results. The sender waits for acknowledgements to bound the amount of unread input. The network runs through `passt` with the same address filter as a container. Its version matters even when small requests work. [A download that ended the machine](trials.md#a-download-that-ended-the-machine).

The host never mounts a disk that a virtual machine has written. A virtual machine reads files back from it too. Before shutdown, the kernel inside flushes changes, returns free space to the host and freezes the disk to leave it clean. It can return unused memory while the machine runs.
