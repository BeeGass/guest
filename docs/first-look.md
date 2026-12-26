# A first look

Five minutes with version 0.1.0. It looks, and changes nothing, neither on your machine nor on another one. You need a terminal, and a machine that you can reach with SSH. Here two of them are called `pi5` and `pi4`.

## 1. Install it

```bash
nix profile add github:BeeGass/guest                                   # with Nix and flakes
cargo install --git https://github.com/BeeGass/guest --locked guest    # with Rust 1.88 or newer
```

Nix has to be 2.30 or newer, and there is no package for Macs with an Intel processor. If it complains about an experimental feature, flakes are switched off: add the line `experimental-features = nix-command flakes` to `~/.config/nix/nix.conf`.

Or take the [finished program](https://github.com/BeeGass/guest/releases/latest) for Linux or macOS, on ARM or x86. It is one file, and uses only the `ssh` and `git` that you have. This puts it into the present folder. Move it to a folder in your `PATH`, or write `./guest` instead of `guest` below:

```bash
curl -fsSL "https://github.com/BeeGass/guest/releases/latest/download/guest-$(uname -s)-$(uname -m).tar.gz" | tar -xzf - guest
```

```console
$ guest --version
guest 0.1.0
```

## 2. Ask a machine whether it can have guests

Use names from `~/.ssh/config`, or `user@server`, or `here` for the machine you are on.

```console
$ guest ask pi5 pi4
pi5  can have guests
     Linux 6.18.65, NixOS 26.11 (Axolotl), aarch64
     disk     999 GB, 34 GB used: 99 GB for one guest, 7 at the same time
     memory   8.4 GB for all guests together
     kernel   a guest can have one of its own
pi4  can have guests
     Linux 6.18.65, NixOS 26.11 (Axolotl), aarch64
     disk     242 GB, 9.2 GB used: 24 GB for one guest, 7 at the same time
     memory   2.0 GB for all guests together
     kernel   a guest can have one of its own
```

Both are ready. A guest can fill a tenth of the disk, and seven can run at the same time before the disk is 80% full. A machine that is not ready says what it lacks:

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

[Get a host ready](hosts.md) says what to do about each of these.

## 3. See what would travel

Go to one of your projects.

```console
$ guest pack
4.1 MB in 211 files would travel, 3 of them with changes that are not committed
stays at home  .env               variables, which may be passwords
stays at home  deploy/server.key  a private key
```

Everything that Git would take travels, also what is not committed yet. Files that usually hold passwords or keys stay, even when Git has them. Any other password is not recognised, so look at the list before you send a project somewhere for the first time. The whole list goes to another program with `--list`, or with `-0` when names can contain anything:

```console
$ guest pack --list | head -3
.gitignore
notes.md
src/part0.rs
```

## 4. See what code in a guest could reach

```console
$ guest reach 1.1.1.1 192.168.1.1 169.254.169.254
open    1.1.1.1          open to every guest that has a network
closed  192.168.1.1      192.168.0.0/16: a private network, at home or in an office
closed  169.254.169.254  169.254.0.0/16: where a rented server gets its settings and passwords
```

The first one is on the internet. The second is a router at home, and the third is where rented servers get their settings and passwords. Names work as well, and are looked up from where you are.

## 5. Use it in a script

The exit code is 0 for yes, 1 for no, and 2 when there is no answer. With `--json` each answer is one line for programs.

```console
$ guest reach --json 100.100.100.100
{"name":"100.100.100.100","address":"100.100.100.100","open":false,"block":"100.64.0.0/10","why":"the private network of a carrier, or of Tailscale"}
```

## What next

- [Commands](commands.md) has every option, and the commands that are planned.
- [The design](design/README.md) explains how guests will work.
- [Verification](verification.md) shows how it was checked, and how you can repeat that.
