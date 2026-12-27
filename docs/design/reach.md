# What code in a guest can reach

> [!NOTE]
> This is how guests will work. Version 0.1.0 does none of it yet.

It is assumed to be your own code with downloaded packages, one of which may be broken or malicious. A hole in the kernel is out of scope, except with `--own-kernel`.

| What | In a guest | Kept that way by |
| --- | --- | --- |
| The host's files | The base, read-only, and what is on the guest's own disk. Nothing else exists. The host's own Nix store is not shown, because the settings of its services can be read there | A file system of its own, `systemd-nspawn` |
| Accounts | Root inside is nobody outside. Every guest has 65,536 account numbers that no other guest uses, and none of the host's own below 65,536 (*proven*) | A user namespace per guest, no added rights |
| Nix's service | Not there. On many machines it trusts whoever may use `sudo`, which amounts to root | Its socket is not shown |
| The internet | Yes, over IPv4, unless `--offline` | `pasta`, an ordinary program that passes connections on. No forwarding, no firewall rule, no new network device on the host |
| The network around the host, Tailscale, the host's own services, the settings that a rented server gets from its provider | No | The kernel's address filter on `pasta` (`IPAddressDeny=`), described below |
| Virtual machines, and the machine below a rented server | No | Only ordinary kinds of connection can be opened (`RestrictAddressFamilies=`), described below |
| Hardware | Nothing, unless `--device` names it and the host offers it | The unit's list of devices |
| Memory, processor, disk | See [Limits](limits.md) | The limits of the group, and the size of the guest's disk |

## The address filter

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../figures/addresses-dark.svg">
  <img alt="A map of all IPv4 addresses. 86.2% are open to guests. Fifteen blocks are closed, the largest of them multicast and reserved addresses, and private networks." src="../figures/addresses-light.svg">
</picture>

For every IPv4 address there is, the list leaves exactly those reachable that the [public register](https://www.iana.org/assignments/iana-ipv4-special-registry) calls globally reachable, less multicast, three addresses and one small block that something nearby answers itself. No entry of the list is superfluous. Both are proven in [`Addresses.lean`](../../proofs/Addresses.lean), and `guest reach` uses the same list [today](../commands.md#guest-reach).

Among the closed ones are the two addresses at which a rented server asks for its settings. One of them looks like any public address, and code in containers has got at secrets through it ([*theirs*, Mandiant](https://cloud.google.com/blog/topics/threat-intelligence/escalating-privileges-azure-kubernetes-services)).

On top of the list come the host's own addresses, each with the network that it is in, so that neighbours with public addresses are closed as well, as in a data centre. If none of them is public, the router's public address is closed too, because many routers show their settings page there when they are asked from inside. Tailscale knows this address, and without Tailscale a public name server is asked for it. The filter follows when it changes. What lies behind a router and has a public address counts as the internet, also when it belongs to the same company or university.

IPv6 is closed altogether, because with it the other machines at home have public addresses as well, and nothing tells them apart from the rest of the world. A host that has nothing else gives its guests no network, and says so.

**The filter belongs to the network helper.** Every connection out passes through `pasta` for a container or `passt` for a virtual machine. systemd applies the filter to all connections of that helper's group (*theirs*). On the whole guest it would also cut the code off from its own 127.0.0.1, where tests often start a server.

Before each start, the helper checks that the kernel actually refuses a connection covered by the filter. If that check fails, the network stays down. Routes inside the container reject closed destinations quickly. In the [network trial](trials.md#2-the-network) the filter also held on its own when those routes were removed.

**There is no exception in it, not even for names.** Many systems have a name service of their own on 127.0.0.53, and a program that listens on all addresses answers there too, so an exception for that address would open more than names. A guest asks the public server 9.9.9.9 instead, and does not learn the names of the machines nearby either. Some networks, in hotels for example, close the way to it. Then the output says so and names `--dns`, which takes any other public server but none nearby.

## Eight rules

Most of them were learned from others.

1. **Every mount has a checked destination.** The helper opens each folder on the way without following links and mounts onto what it opened. It refuses a changed project path and names `--fresh`. The container launcher also gets a private view of the file system, with real directories for the mounts it sets up itself. These checks apply to downloaded images and at every restart. [Why paths matter](sources.md#projects).
2. **Apart from that, the copy of the helper that is root never opens a path inside a guest.** The files are written, read and compared by the copy inside the container, which is root of the container only, and what it answers is passed on without being read. When it asks the kernel whether a program still has a file open, it takes on the account that owns the file for that moment, because apart from the host's own root only the owner gets an answer (*theirs*).
3. **Every way through `pasta` is closed by name.** Its defaults forward ports and map the gateway to the host's own loopback address (*theirs*, measured by flong). The helper also turns off automatic DNS forwarding and waits for the process number in the ready file before it starts a command.
4. **Only ordinary kinds of connection can be opened**: Unix, IPv4, IPv6 and netlink. One that virtual machines use, VSOCK, belongs to no container's network (*theirs*, the source of Linux 6.18), so neither `systemd-nspawn` nor the address filter stops it. Through it, code could reach the virtual machine of another guest. `io_uring`, another way to ask the kernel for things, opens connections past such a list and is closed too, as in Docker (*theirs*).
5. **A variable from `--env` never appears in the settings of a unit**, because every account on the host can read those. It goes through a file in `/run` that only the guest can open.
6. **What Nix fetches and builds for a flake runs inside the container**, with the same limits and the same address filter. Nix's own service on the host is never asked: it has limits of its own, and the downloads of a flake would reach the network around the host through it.
7. **Bases and images are stored once and never changed**, and nothing outside writes into a stack that is in use, because the kernel leaves open what happens then (*theirs*). Everything on disk is stored with the account numbers that a guest knows, 0 to 65,535, also the guest's own disk. Each layer gets the accounts of the guest when it is mounted, and then they are stacked. That shows the same as changing the finished stack, which the kernel can only do since Linux 7.3, and a guest can get other numbers at every start (*proven*, [`Layers.lean`](../../proofs/Layers.lean)). They come from the range that systemd [sets aside for containers](https://systemd.io/UIDS-GIDS/), 524,288 to 1,879,048,191 (*theirs*), without those that something else there has taken. The files of the layers are written by a process without rights.
8. **What comes back is checked on your machine.** A file from there can only land in `.guest/<host>/`, never through a link and never under a name that leads out of it. Before anything is taken over into the project, its name is shown.
