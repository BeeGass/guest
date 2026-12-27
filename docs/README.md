# Documentation

| You want to | Page | Kind |
| --- | --- | --- |
| see in five minutes what it does today | [A first look](first-look.md) | Tutorial |
| get a machine ready for guests | [Get a host ready](hosts.md) | How-to |
| look up a command, an option or an exit code | [Commands](commands.md) | Reference |
| know how guests will work, and why like this | [The design](design/README.md) | Explanation |
| see startup and build times, failures and cleanup on the test machines | [Six trials](design/trials.md) | Reference |
| know what is proven, and what is not | [Verification](verification.md) | Explanation |
| look up a rule of a model or a theorem | [Models](../models/README.md), [Proofs](../proofs/README.md) | Reference |
| change something | [Contributing](../CONTRIBUTING.md) | How-to |

## Status

| Part | State |
| --- | --- |
| `guest ask`, `guest pack`, `guest reach` | They work. They look, and change nothing |
| The design of a run, its limits and its removal | Written down. Where the order of steps matters, models and proofs have checked it |
| Six [trials](design/trials.md) with a throwaway prototype | Measured on two Raspberry Pis, Debian, Ubuntu and a Mac running Linux under Lima |
| Running code in a guest | Planned. The [acceptance tests](design/trials.md#what-has-to-be-true-at-the-end) describe what the program must do |

## Terms

- **Your machine**, or **here**: where the command is typed, with the project on it.
- **Host**, or **there**: the machine on which the code runs. Both can be the same.
- **Guest**: one project on one host, with its files, downloads and network. It exists until it is removed. Its number is made from the name of your machine, the project's path, and the kind of base and kernel, so the same folder always finds the same guest.
- **Run**: one command in a guest. A guest can have several, also at the same time. They see each other as on an ordinary machine: the same files, processes and network.
- **Helper**: the small part of `guest` that works on the host. It travels along. One copy works outside the container, as root, and another one inside it, where it is root of the container only.
- **Disk of a guest**: one file on the host's disk, with a file system of its own in it. Whatever the guest writes goes there. The file takes the space that is used, up to a size that the kernel holds it to.
- **Container**: processes with their own file system, process list, network and accounts. They share the kernel of the host, unlike a **virtual machine**, which has its own.
- **Group**: processes that the kernel limits together and systemd ends together. No process can leave its group.
- **Stack**: folders laid on top of each other so that they look like one. A change goes into the topmost, and the others stay as they are.
- **Base**: what a container starts from, read-only. Either a small NixOS with common tools, or an **image**: a downloaded Debian, Ubuntu and so on, which is a stack of layers itself.
- **Prepared host**: one on which a NixOS module has made everything ready, so that a first run starts in seconds. Every other host gets what it needs with the first guest, and loses it with the last.

## How sure something is

- *Proven*: a machine has checked it, with a proof for any number of cases, or with a model for a few of them. [One command](verification.md#repeat-it) repeats both.
- *Measured*: on real machines, on 25 and 26 December 2026.
- *Theirs*: it comes from the project's own pages or source, which are [listed](design/sources.md).
- *Expected*: it still has to be shown.
