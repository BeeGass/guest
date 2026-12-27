# Security

## Report a hole

Please [report it privately](https://github.com/BeeGass/guest/security/advisories/new) and not in an issue. Only the maintainer can read it there, and a fix can be prepared before others learn of it. Say what you did, what happened, and which version it was (`guest --version`).

Fixes go into the newest version. Older ones do not get any.

## What counts as one

In the program, which looks and changes nothing:

- `guest pack` lets a password or a key travel that it should have [kept at home](docs/commands.md#guest-pack).
- `guest reach` calls an address closed that is not on the proven list, or the other way round.
- A machine that `guest ask` talks to, or a file that `guest pack` looks at, can make it do something else: run a program, change a file, or steer the terminal with an answer or a name. The settings of a repository are such a file.
- It changes anything at all, here or there.

The same reporting process covers the [design and prototype trials](docs/design/trials.md). Examples include

- a way for code in a guest to the files, services or accounts of the host, or to the network around it
- a way to fill the host's disk, or to leave something behind
- an attack on your machine by a host or a guest, through what comes back from there

An argument is enough for the design. A model or a proof that is wrong counts as well.

## What is known

- A guest shares the kernel of its host. A hole in that kernel is a way out, and `--own-kernel` is meant for code that might look for one.
- A guest reaches the internet, so it can send away whatever it was given.
- A password in a file that does not look like one is not recognised, and travels.
- Git [does not promise](https://git-scm.com/docs/gitsecurityboundary) to be safe in a `.git` folder that somebody else has made. `guest pack` switches off every program in it that we know of. If you know another, please report it.
- What a machine writes to standard error is shown as `ssh` hands it on. Otherwise the hint to touch a security key would be lost.
