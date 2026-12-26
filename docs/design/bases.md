# Bases

> [!NOTE]
> This is how guests will work. Version 0.1.0 does none of it yet.

A guest starts from a base, which it shares with others and cannot change. It is a small NixOS or the image of another Linux. This page has four ways to use them, and a kernel of its own as a fifth.

## An ordinary project

A small NixOS with common tools, in one packed file, and with a loader for programs that were built for other Linux systems (`nix-ld`), because the version managers download such programs. What a project needs is read from its files: `pyproject.toml` or `uv.lock`, `Cargo.toml`, `package.json`, `lean-toolchain`, `go.mod`, `CMakeLists.txt`, `Makefile`. On a host that was not prepared, the base is put together from the public cache and treated like an image: it is there once, never changes, and goes with its last guest.

## Another Linux

`--on debian:13` takes an image from Docker's public registry or any other one, downloaded by `skopeo` and checked by its hashes. Each of its layers becomes one packed, read-only file (`erofs`). The packer reads the layer as it arrives, so that it is never unpacked on the host's disk, and it translates the marks with which a layer says that a file below it is gone.

The blocks in these files are always 4,096 bytes, whatever the host uses. Otherwise the packer takes the size of the host's memory pages, which is 16 KB on a Raspberry Pi 5, and no kernel with smaller pages could read the file. The other way round, a kernel with larger pages reads small, compressed blocks since Linux 6.8 (*theirs*). That is why a host with large pages needs that version.

Under the layers of the image lies the store of the base, so that `uv`, `rustup` and Node are there too, behind the system's own programs. A compiler always comes from that Linux, because one from Nix would produce programs for Nix. Alpine has another C library, so there all tools come from Alpine itself.

## A NixOS service

`--service ./notes.nix` takes a file with a NixOS module and really starts the service in it. Your machine works out the system for the other one, so most packages are already there, in the base or in the host's store. The helper reads from that store exactly the packages on the list that came from your machine, and hands those that the base lacks into the container, where they take their space on the disk of the guest. The container starts like a machine, reports services that failed, and opens the ports on your machine. After an edit, `guest again` brings the running one up to date: new packages take the same way, through the running container, because nothing may be changed below a stack in use.

## A flake

If the project has one, its `devShells.default` provides the tools. `--checks` builds its `checks` in Nix's own sandbox, inside the container. Your machine works out what is needed and sends the plan through the open connection, because Nix would open one of its own. Where that does not work, because the flake builds something while it is being read or because there is no Nix on your machine, the host works it out.

## A kernel of its own

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../figures/measured-dark.svg">
  <img alt="Three measurements. The programs for a kernel of its own take 108 MB with crosvm instead of 1,614 MB with QEMU. The Git data of a large project take 14 MB instead of 81. A service that leaks memory is restarted after 8 seconds, instead of 57 with a soft limit." src="../figures/measured-light.svg">
</picture>

`--own-kernel` runs the same base and commands in a small virtual machine, with `crosvm` and without root. This is the strongest wall there is, and it costs memory and a slower start, so it has to be asked for.

The base and the disk of the guest are its disks, so no folder has to be shared with it, and the two kernels do not have to agree on anything. Its own uses memory pages of 4 KB. That of a Raspberry Pi 5 uses 16 KB, which some programs cannot handle. When a run fails with the message that is typical for it, the result suggests this option.

The copy of the helper inside talks through a line that only the two have. The network goes through `passt`, which is what `pasta` is called when it serves a virtual machine, with the same address filter on it. The host itself never opens a disk that a virtual machine has written, because a forged one could attack the kernel that reads it. So this is a guest of its own next to the ordinary one, and when something has to be read from its disk, a virtual machine does that too. Before it ends, it tells its disk which space is free again, so that the host gets that back. Memory that it no longer needs goes back while it runs.
