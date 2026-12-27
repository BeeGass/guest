# guest

[![Check](https://github.com/BeeGass/guest/actions/workflows/check.yml/badge.svg?branch=main)](https://github.com/BeeGass/guest/actions/workflows/check.yml?query=branch%3Amain)
[![Release](https://img.shields.io/github/v/release/BeeGass/guest?color=blue)](https://github.com/BeeGass/guest/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Built with Rust](https://img.shields.io/badge/dynamic/toml?url=https%3A%2F%2Fraw.githubusercontent.com%2FBeeGass%2Fguest%2Fmain%2Frust-toolchain.toml&query=%24.toolchain.channel&prefix=Rust%20&label=built%20with&color=orange)](rust-toolchain.toml)
[![Proofs in Lean](https://img.shields.io/badge/dynamic/regex?url=https%3A%2F%2Fraw.githubusercontent.com%2FBeeGass%2Fguest%2Fmain%2Flean-toolchain&search=.%2A%3Av%28.%2B%29&replace=Lean%20%241&label=proofs&color=blue)](proofs/README.md)
[![Models in TLA+](https://img.shields.io/badge/models-TLA%2B%201.7.4-blue)](models/README.md)

**A place for your code on another machine, for as long as it needs it.**

Code often has to run on a machine that it was not written on. `guest` is made to send it there with one command, let it run in a room of its own, bring the result home, and leave nothing behind: from a laptop to a Raspberry Pi, from one server to another, or to a rented one that has never seen it.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/figures/overview-dark.svg">
  <img alt="Your files go from your machine to a host, which is drawn as a house. Each guest has a room and a disk of its own. The host's own files, services and accounts are behind a wall. Guests reach the internet, but nothing nearby. Output, ports and edits come back, and nothing remains of a guest that has left." src="docs/figures/overview-light.svg">
</picture>

> [!IMPORTANT]
> **Version 0.1.0 only looks.** It tells you which machines can have guests, what files would travel there and which addresses code could reach. Running code in a guest is planned. A throwaway prototype tested the design on two Raspberry Pis, a Mac, Debian and Ubuntu. [Results of all six trials](docs/design/trials.md).

The name is what it is: **G**arbage-collected, **U**ser-namespaced, **E**phemeral **S**andboxes for **T**esting. A good guest brings its own things, stays in its room, and leaves the place as it was. The machine that it stays on has always been called the host.

[First look](docs/first-look.md) · [Commands](docs/commands.md) · [Design](docs/design/README.md) · [Verification](docs/verification.md) · [Contributing](CONTRIBUTING.md)

## Install

With [Nix](https://nixos.org/download/) and flakes:

```bash
nix profile add github:BeeGass/guest
```

With [Rust](https://rustup.rs) 1.88 or newer:

```bash
cargo install --git https://github.com/BeeGass/guest --locked guest
```

Or take the [finished program](https://github.com/BeeGass/guest/releases/latest) for Linux or macOS, on ARM or x86. It is one file of about half a megabyte, and uses only the `ssh` and `git` that you have. This puts it into the present folder, where it starts as `./guest`:

```bash
curl -fsSL "https://github.com/BeeGass/guest/releases/latest/download/guest-$(uname -s)-$(uname -m).tar.gz" |
  tar -xzf - guest
```

## What it does today

**Ask machines whether they can have guests**, how many, and how large. It takes one SSH connection each, needs no root and changes nothing there.

```console
$ guest ask pi5 pi4
pi5  can have guests
     Linux 6.18.65, NixOS 26.05 (Yarara), aarch64
     disk     999 GB, 34 GB used: 99 GB for one guest, 7 at the same time
     memory   8.4 GB for all guests together
     kernel   a guest can have one of its own
pi4  can have guests
     Linux 6.18.65, NixOS 26.05 (Yarara), aarch64
     disk     242 GB, 9.2 GB used: 24 GB for one guest, 7 at the same time
     memory   2.0 GB for all guests together
     kernel   a guest can have one of its own
```

**See what would travel** from a project, before anything does. Edits that are not committed come along. Files that usually hold passwords or keys, such as `.env`, stay at home, even when Git has them. Any other password is not recognised, so look at the list first.

```console
$ guest pack
4.1 MB in 211 files would travel, 3 of them with changes that are not committed
stays at home  .env               variables, which may be passwords
stays at home  deploy/server.key  a private key
```

**See what code in a guest could reach.** The list behind it is proven to be right for every IPv4 address there is.

```console
$ guest reach 1.1.1.1 192.168.1.1 169.254.169.254
open    1.1.1.1          open to every guest that has a network
closed  192.168.1.1      192.168.0.0/16: a private network, at home or in an office
closed  169.254.169.254  169.254.0.0/16: where a rented server gets its settings and passwords
```

All three have an exit code for scripts, and speak JSON with `--json`. The [first look](docs/first-look.md) takes five minutes.

## What comes next

These commands do not work yet. They are what the design is for:

```text
guest pi5                               a shell there, in a copy of this folder
guest pi5 pi4 -- cargo test             the same tests on both, one result each
guest me@server --once -- make test     leaves by itself when the tests have ended
guest pi4 --on debian:13 -- make test   on Debian instead of NixOS
guest pi5 --service ./notes.nix         a NixOS service, really started
guest pi5 --own-kernel -- ./risky       in a small virtual machine
guest done                              remove it, and check that nothing is left
```

What you will be able to rely on was checked before anything was built. It holds for the plan, and the program will have to show that it follows it:

| Promise | How it was checked |
| --- | --- |
| [When a guest has left, nothing of it is there](docs/design/removal.md), also after a power cut in the middle | Proven for any number of guests on a prepared host, and every order of steps for two on any other |
| [A command never starts twice](docs/design/run.md#a-command-never-starts-twice), also when the connection breaks just before the answer | Every order of steps, for two commands |
| [No edit is lost](docs/design/run.md#no-edit-is-lost) when files are sent or a guest is removed, also one that is saved in the middle of it | Proven for any number of edits |
| [No old build result passes for a new one](docs/design/run.md#no-old-result-passes-for-a-new-one), also when the clock is set back | Proven for any number of files, and with a clock that is set back, every order of steps for three |
| [Guests never fill the host's disk](docs/design/limits.md#the-disks-of-all-guests), whatever they write and however fast | Proven for any number of guests |
| [A guest reaches the internet, and nothing nearby](docs/design/reach.md#the-address-filter) | The list of closed addresses is proven, for every IPv4 address |

## In numbers

| How many | Of what |
| ---: | --- |
| **50** | rules in 6 models. Without any one of them, something breaks |
| **2,208,958** | different states searched, with power cuts and ended programs in between |
| **23** | theorems, none with a gap |
| **4,294,967,296** | addresses, and for each it is proven whether a guest should reach it |
| **< 2 min** | to repeat all 87 checks on a laptop, with one command |

### No rule without a reason

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/figures/rules-dark.svg">
  <img alt="Six models with fifty rules. Each dot is a rule, placed at the number of steps after which something breaks without it, between 3 and 14. With all rules nothing breaks in up to 929,464 states." src="docs/figures/rules-light.svg">
</picture>

A model checker goes through every order in which things can happen. Half of the ways to a broken promise are nine steps long or longer, which a test almost never hits. [What each rule prevents](models/README.md).

### Everything nearby is closed

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/figures/addresses-dark.svg">
  <img alt="A map of all IPv4 addresses. 86.2% are open to guests. Fifteen blocks are closed, the largest of them multicast and reserved addresses, and private networks." src="docs/figures/addresses-light.svg">
</picture>

Along this curve, neighbouring addresses stay neighbours. Fifteen blocks are closed, among them the places where rented servers get their settings and passwords. None is missing and none is too many. [How it is kept that way](docs/design/reach.md).

### The disk of the host cannot fill up

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/figures/disk-dark.svg">
  <img alt="How full a disk of 242 GB gets. When every guest counts as full from its first command on, seven guests run and the eighth waits, at 74% of the disk. When only what is written counts, the tenth guest fills the disk." src="docs/figures/disk-light.svg">
</picture>

Every guest has a disk of its own, which is one file, and counts as full while something runs in it. [All limits](docs/design/limits.md).

### On two Raspberry Pis

With a network and the base already in place, the prototype finished its first command in **154 ms on a Pi 5** and **588 ms on a Pi 4** (medians of ten starts each). The same offline build took about 27 and 109 seconds. On both machines the mean build time with a disk in a file was within 2.1% of the time in a folder. [Measurements and limits of the comparison](docs/design/trials.md#build-time).

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/figures/measured-dark.svg">
  <img alt="Median prototype container start times offline and with networking were 150.5 and 154 ms on the Pi 5, 545 and 588 ms on the Pi 4. Earlier measurements compare VM tools (1,614 and 108 MB), Git data (81 and 14 MB) and service restarts (57 and 8 seconds)." src="docs/figures/measured-light.svg">
</picture>

Eleven projects that solve parts of this were studied first. `guest` has to be at least as good as each of them at what it does best. [The comparison](docs/design/comparison.md).

## Where things are

```text
crates/guest/   the program, without dependencies
models/         six models in TLA+, and what each rule prevents
proofs/         six files of proofs in Lean, and what they say
results/        what the last check reported
docs/           how to use it, how guests will work, and why
tools/          check.sh repeats every check, figures/ draws the pictures from the results
flake.nix       the package, a shell with all tools, and the checks
```

Every example of this program on these pages is run by a test. The figures of rules, addresses and disks are drawn from the results and the program. One that is out of date fails the [checks](https://github.com/BeeGass/guest/actions).

## Contributing

Reports of a machine on which `guest ask` is wrong are the most useful thing right now, and arguments against a [decision](docs/design/decisions.md) are welcome too. [CONTRIBUTING.md](CONTRIBUTING.md) says how, [AGENTS.md](AGENTS.md) says it for coding agents, and [SECURITY.md](SECURITY.md) says where to report a hole.

## License

[MIT](LICENSE)
