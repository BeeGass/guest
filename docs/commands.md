# Commands

Version 0.1.0 has three commands. They look, and change nothing. The [planned ones](#planned) are below them.

```console
$ guest --help
A place for your code on another machine, for as long as it needs it.

This version looks and changes nothing. It tells you what to expect before you let anybody in:

  guest ask <machine>...            can it have guests, how many, and how large
  guest pack [folder]               what would travel there, and what stays at home
  guest reach <address or name>...  whether code in a guest can reach it
  guest reach --list                all addresses that are closed to guests

  <machine> is a name from ~/.ssh/config, user@server, or `here`.

Options:
  --json         one line for programs instead of a text for people
  --list, -0     with `pack`: only the paths, one per line or with a zero after each
  --help, --version

It ends with 0 for yes, with 1 for no, and with 2 when there is no answer.
Running code on another machine is designed, and not built yet:
https://github.com/BeeGass/guest
```

| Exit code | Meaning |
| --- | --- |
| 0 | Yes: every machine can have guests, every address is open, or the folder has been read |
| 1 | No: a machine lacks something, or an address is closed |
| 2 | No answer: a machine could not be reached, a folder could not be read, or the command was not understood |

Answers go to standard output, and complaints to standard error. Colours appear only in a terminal, and not when `NO_COLOR` is set.

## guest ask

`guest ask <machine>...` says whether machines can have guests, how many, and how large. A machine is a name from `~/.ssh/config`, `user@server`, or `here`.

It opens one SSH connection to each, with your own settings, and hands [a short script](../crates/guest/src/questions.sh) to the shell there. The script only reads, needs no root and leaves nothing. SSH can ask for a password or a security key as always.

```console
$ guest ask pi4
pi4  can have guests
     Linux 6.18.65, NixOS 26.11 (Axolotl), aarch64
     disk     242 GB, 9.2 GB used: 24 GB for one guest, 7 at the same time
     memory   2.0 GB for all guests together
     kernel   a guest can have one of its own
```

| Line | What it means |
| --- | --- |
| `missing` | Something that a host needs and this one lacks. [Get a host ready](hosts.md) says what to do |
| `disk` | How large the disk under `/var/lib` is and how much of it is used. If there is room, also how much a guest could fill, and how many guests could run before 80% are used. The arithmetic is [explained](design/limits.md#the-disks-of-all-guests) and proven |
| `memory` | Half of the machine's memory, which all guests share |
| `kernel` | Whether the machine can run virtual machines, which a guest with a kernel of its own needs |

It sees that `sudo` is there, and not whether your account may use it.

With `--json` there is one line per machine:

```console
$ guest ask --json pi4
{"machine":"pi4","can":true,"missing":[],"system":"Linux","kernel":"6.18.65","os":"NixOS 26.11 (Axolotl)","processor":"aarch64","page":4096,"systemd":260,"memory":2009708544,"disk":{"size":242176000000,"used":9297920000,"limit":193740800000,"guest":24217600000,"at_once":7,"stay":60544000000},"own_kernel":true}
```

| Field | Type | Meaning |
| --- | --- | --- |
| `machine` | text | The name that was given |
| `can` | yes or no | It can have guests |
| `missing` | list of texts | What it lacks |
| `system`, `kernel`, `os`, `processor` | text | What it says about itself. Empty when it says nothing |
| `page` | bytes | The size of its pages of memory |
| `systemd` | number or `null` | The version, when systemd runs the machine |
| `memory` | bytes | For all guests together |
| `disk` | object or `null` | `size` and `used` of the disk, `limit` for starting a run, `guest` for the disk of one, `at_once` for how many can run, and `stay` for what all can hold while nothing runs. Without room for a guest, `guest` and `at_once` are 0 |
| `own_kernel` | yes or no | A guest can have a kernel of its own |

## guest pack

`guest pack [folder]` says what would travel from a project. Without a folder it takes the current one. In a repository it looks at all of it, wherever in it the folder is, and says which folder that was. A folder that its repository ignores is looked at by itself.

```console
$ guest pack
4.1 MB in 211 files would travel, 3 of them with changes that are not committed
stays at home  .env               variables, which may be passwords
stays at home  deploy/server.key  a private key
```

- **With Git**, everything travels that Git tracks or would add, as it is now, committed or not. The same goes for submodules. What `.gitignore` names and Git does not track is not even mentioned, and what was deleted does not travel.
- **Without Git**, everything travels but caches: folders with a [`CACHEDIR.TAG`](https://bford.info/cachedir/), as `cargo` and others write it, and folders called `.something_cache`.

Git is only asked. It does not touch its index and fetches nothing. The settings of a repository can name programs for Git to start, and those are switched off, so a file that Git LFS looks after can count as changed although only its time is. What Git has to say besides, for example that it could not open a folder, goes to standard error.

| Stays at home | How it is known |
| --- | --- |
| Variables, which may be passwords | The name is `.env` or goes on after it, as in `.env.local` and `.env-prod`, or it ends in `.env`. Templates travel: names with the word `example`, `sample`, `template` or `dist` in them |
| Passwords for other services | The name is `.netrc`, `_netrc`, `.git-credentials`, `.pgpass` or `.pypirc` |
| Private keys | A line of the file begins with `-----BEGIN ... PRIVATE KEY-----`, also after blanks. In JSON, YAML and TOML it can be in the middle of a text. A key of [age](https://age-encryption.org) counts anywhere. Files over 64 KB are not read. Or the name ends in `.p12`, `.pfx`, `.jks`, `.keystore`, `.kdbx` or `.ppk` |
| Another repository | It lies in this one, and is not a submodule |
| A cache | See above |

Copies stay as well, whether an editor or a person has made them: `.env~`, `#.env#`, `prod.env.bak`, `.netrc.old`.

> [!WARNING]
> A password in any other file is not recognised. Look at the list before you send a project somewhere for the first time.
>
> Git [does not promise](https://git-scm.com/docs/gitsecurityboundary) to be safe in a `.git` folder that somebody else has made. If a repository came to you as an archive, make a clone of it first.

`--list` writes only the paths of what would travel, one per line, and `-0` ends each with a zero byte, because the name of a file can contain a line break. With `--json` there is one object with `folder`, `files`, `bytes`, `uncommitted` (`null` without Git) and `stays`, a list of `path` and `why`.

## guest reach

`guest reach <address or name>...` says whether code in a guest could connect to something. Names are looked up on your machine, and every address that is found gets a line. If a name has addresses of both kinds, only those of IPv4 count, because a guest has no others.

```console
$ guest reach 9.9.9.9 100.100.100.100 2606:4700:4700::1111
open    9.9.9.9               open to every guest that has a network
closed  100.100.100.100       100.64.0.0/10: the private network of a carrier, or of Tailscale
closed  2606:4700:4700::1111  guests have no IPv6
```

`--list` writes the blocks that are closed to every guest, for a firewall of your own, for example. For each of the 4,294,967,296 addresses it is [proven](../proofs/Addresses.lean) that the list treats it as it should.

```console
$ guest reach --list
0.0.0.0/8
10.0.0.0/8
100.64.0.0/10
127.0.0.0/8
168.63.129.16/32
169.254.0.0/16
172.16.0.0/12
192.0.0.0/24
192.0.2.0/24
192.88.99.0/24
192.168.0.0/16
198.18.0.0/15
198.51.100.0/24
203.0.113.0/24
224.0.0.0/3
```

With `--json` each address gets an object with `name`, `address`, `open`, `block` (`null` when it is in none) and `why`.

> [!NOTE]
> Once guests run, the addresses of the host itself are closed as well, with the networks that they are in, and so is the public address of the router if the host has none. `guest reach` does not know them.

## Planned

None of this works yet. What is asked for says so, and ends with 2:

```console
$ guest pi5 -- cargo test
guest: this version cannot run anything on pi5 yet; see guest --help
```

```text
guest pi5                               a shell there, in a copy of this folder
guest pi5 pi4 -- uv run pytest          the same command on both, one result each
guest here -- make test                 on this machine
guest me@server.example -- cargo test   on any Linux, with nothing installed there
guest pi5 --once -- cargo test          the guest leaves by itself when the command has ended
guest pi4 --on debian:13 -- make test   on Debian instead of NixOS
guest pi5 --service ./notes.nix         a NixOS service, really started, its address on your machine
guest pi5 --checks                      the tests that the project's flake describes
guest pi5 --own-kernel -- make test     in a small virtual machine
guest pi5 --keep-running -- npm start   gives the prompt back, and goes on by itself

guest again                             the last command on the same hosts, with the code as it is now
guest list                              every guest on every host: age, size, edits that are not here yet
guest logs pi5                          the output of a run, live while it goes on, and its ports
guest bring pi5 [path...]               files from there; without a path, what was changed there
guest done [pi5 | number]               remove it now, and check that nothing is left
guest check pi5                         show with a hostile sample that the promises hold
```

| Option | Meaning |
| --- | --- |
| `--once` | A guest of its own that leaves when the command has ended and its result is here |
| `--for 3d` | The guest leaves three days after it was last used |
| `--fresh` | A clean copy of the project on the present base, with the downloads of the last run |
| `--setup <command>` | Once per guest, as root of the container, for example `apt-get install -y libpq-dev`. It is remembered for this project and this base, every run says so in one line, and `--forget` clears it |
| `--root` | The command itself as root of the container |
| `--with <file>` | Send a file that would stay at home, such as `.env`. It has to be named every time |
| `--without <folder>` | Leave a folder out. This is remembered in the same way |
| `--env NAME`, `--env-file .env` | Pass a variable. It is kept in memory only |
| `--device <name>` | Hardware that the host offers to guests |
| `--port 43210` | Open this port on your machine too |
| `--offline` | No network at all |
| `--dns <address>` | Another public name server, where a network closes the way to the usual one |
| `--memory 10G`, `--disk 200G` | More than the usual limits |
| `--json` | One line for programs per host |

With a host, `guest done` removes every guest of this project there, also those made with `--once`. Without one it does so on every host, and with a number it removes only that one. It asks first when something still runs in one of them, or when edits are not on your machine yet. `guest list` asks only the hosts that already have an open connection, so it never asks for a security key. The others are shown as they were last seen, with the time.

A machine cannot have the name of a command. If one of yours does, give it another one in `~/.ssh/config`, or write `user@name`.
