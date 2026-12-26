# A run

> [!NOTE]
> This is how guests will work. Version 0.1.0 does none of it yet.

What happens between the command and its result, and why a command never starts twice, no edit is lost and no old result passes for a new one.

## How long a guest stays

**It stays.** `guest pi5` goes back into the same guest, `guest again` repeats the last command in it, and what was installed is still there. When nothing runs in it any more, the container ends, its disk is put away, and the guest costs only the space it uses. After a restart of the host its programs are gone and the guest is still there. Neither a guest nor a run has a time limit.

**It leaves** with `guest done`, or by itself if that was chosen when it was made: with `--once` as soon as the command has ended and its result is here, with `--for 3d` three days after it was last used. It never has to leave because space is short. Then no new run begins instead ([Limits](limits.md)).

So that none is forgotten, `guest list` shows how many guests a host has, how old and how large they are, and names those that nobody has used for two weeks.

When your machine is away at that moment, because it sleeps or has no network, the output, the result and the edits are kept there until it has fetched them, for a week at most. Everything else goes on time (*proven*).

A guest keeps the base it was made with, so nothing changes under it. `--fresh` takes the present one.

## Eight steps

1. **Choose the files.** Everything Git would take, including edits and new files that are not committed, in submodules as well. A folder without Git sends everything except caches. `.env` files and private keys are never sent, not even when Git has them, unless `--with` names them, and one line says what was left out. Templates such as `.env.example` are sent. `guest pack` shows all of this [today](../commands.md#guest-pack).
2. **Take the repository along.** Tools ask Git for the version of a project, and some cannot be built without it. The guest gets all commits, messages and tags, but only the contents of the current commit. So nothing travels along that was committed once and removed later, and what is left out in step 1 is missing here too. It is marked as left out, so Git there neither reports it as deleted nor tries to fetch it. Versions come out right, and the largest repository that was tried needs 14 MB for this instead of 81 MB (*measured*).
3. **Connect.** One SSH connection per host, shared by everything that follows, as `~/.ssh/config` sets it up. A security key is asked for once, when no connection is open. The helper starts with `sudo`, talks over that connection and ends with it. Nothing listens on the network. On the same machine there is no connection, only `sudo`.
4. **Compare and send.** Your machine sends a list of paths, sizes, times and BLAKE3 hashes, the helper answers with what it lacks, and only that is sent. It is first put next to the project, and the files change places only when all of it is there. What was deleted here is deleted there if it came from here. What a run made, such as `target/` or `.venv`, stays. Which files it has already read, the helper notes on the disk of the guest. After a power cut the guest gets a new disk ([Limits](limits.md)), so no file passes for whole that only looks right and is empty.
5. **Prepare.** The base, the tools and the project's own packages, as the table below says. The container sees one stack: the base, and on top of it whatever the guest changes or installs. Only the project and the home folder are ordinary folders in it, so that files can change places there while something runs. What is missing is fetched by a Nix that runs inside the container, with the container's limits, into the guest's own store. For a `--service`, packages that the host has are read from its store instead and handed into the container, where the same Nix adds them.
6. **Start.** The container starts with the first run and ends with the last. Its first process is a copy of the helper, which starts every run and does all the work on files. So a run has the rights of the container and no others, its terminal is one of the container's own, and nothing ever enters from outside. With `--service`, where NixOS itself is the first process, the copy is one of its services. Each run has a group of its own inside the container's, so one that runs out of memory does not take the others with it. The project appears at the same path as here if that is below `/Users` or `/home`, so a path in an error message can be clicked, and otherwise at `/work/<name>`.
7. **Watch.** A small process of the helper, outside the container, holds the other end of the terminal, not SSH. It writes the output to a file and passes on keys, Ctrl-C and the size of the window. When the connection breaks or your machine sleeps, the run goes on, and the same command returns to it, also to a shell. A second Ctrl-C within two seconds ends the run.
8. **Finish.** However a run ends, also when the kernel ended it for its memory, the exit code, the time, the highest memory use and the data written are noted. If the process that watches it dies, or the power fails, the result says that it was cut. A result is saved here before it is shown, and goes there only after that.

`guest` itself ends with the exit code of the command. With several hosts it is 0 when all of them succeeded, else 1.

Everything that works for a guest is in one group: the container, its network, and the small processes that watch its runs. The helper asks the host's systemd for that group before anything else, and `systemd-nspawn` stays in it and registers nothing of its own (`--keep-unit`, `--register=no`). All these groups are in one for the whole host. Limits are set on both, and either can be ended as a whole.

What is installed before the command, once per guest and again when the lock file has changed:

| Project | What `guest` does |
| --- | --- |
| Python, Rust, Go | Nothing. `uv run`, `cargo` and `go` fetch what they need |
| Node | `npm ci`, `pnpm install` or `yarn install`, by the lock file |
| Lean with Mathlib | `lake exe cache get`, because building Mathlib on a small machine takes many hours |
| Anything, on another Linux | The compiler, `make`, `git` and certificates of that Linux, with its own package manager (`apt`, `dnf`, `apk`, `pacman` or `zypper`) |

A library beyond that is named once with `--setup`.

## A command never starts twice

*Proven*, also when a connection breaks and the request has to be sent again. Each guest keeps a list of its started runs in memory, and every request names the list it was made for. When that list is gone, after a power cut or together with the guest, the request starts nothing, and the answer says so. This needs no flush. [`Run.tla`](../../models/Run.tla) shows three ways in which a command starts twice without these rules, one of them without any failure at all.

## Nobody waits for the last files

When the last run has ended, everything is written to the disk of the guest while that disk is still attached, and only then it is put away. After a large build on a memory card this can take a while, but the prompt is back already, and a run that comes in the meantime takes the disk over as it is (*proven*).

The order matters. If the disk were detached first, the kernel would write what is missing during that step, and nobody could attach the disk again until it is done (*theirs*, the source of Linux). So the helper keeps the disk attached with a file handle, writes everything out, and lets go last.

## No edit is lost

*Proven*, in [`Edits.lean`](../../proofs/Edits.lean) for any number of edits, transfers, power cuts and removals. A new file changes places with the old one, and only then is the old one looked at. A file that was deleted here is first moved aside there, and then looked at. If it is not known to have come from here, or if a program still has it open for writing, it is kept and comes back as [Results](results.md) says. So even an edit that is saved at that very moment is still there. A removal works in the same way: it ends whatever runs, then copies out what is not here yet, and lets the disk of the guest go only when that copy is safe on the disk of the host. Only what had not reached the guest's disk when the power failed is gone, as on any machine.

## Who changed a file

Whether a file comes back as an edit depends on who changed it, and the file itself does not say. So the files are compared whenever a shell or a command begins or ends, and the kernel is asked which shells have used processor time since the last look. One that has not cannot have changed anything. So a shell that is merely open in another window does not turn the work of a command into an edit (*proven*). Only when both did something at the same time is there no way to tell, and then the change counts as an edit, because that loses nothing.

Comparing the files takes a moment, and the shells go on meanwhile. So the processor time that they have used is read twice, before the files are read and after. With one reading, an edit that is saved in between would pass for the work of a command, thirteen steps into the model. The shells are held only for the instant of each reading, because the kernel notes the time of a running program only now and then. If they were held while the files are read, a program started with `--keep-running` would stall every time.

## No old result passes for a new one

*Proven*, in [`Builds.lean`](../../proofs/Builds.lean). A file gets the time at which it arrives, and that is in a later second than the last thing that happened in the guest. It has to be a whole second, because Python compares only those: an edit of the same size in the same second was not noticed (*measured*). A transfer waits for this once, for up to a second, and not once per file, and a command without new files does not wait. No file changes under a running command: a second command that needs other files waits, and says so. Nobody waits for a shell or a program started with `--keep-running`, so a build that is started there by hand during a transfer is not covered. Nor is a tool that looks at whole seconds only, when a generated file that is out of date comes along ([Verification](../verification.md#what-this-does-not-show)).

**Within that second the files keep the order that their times have here**, a billionth of a second apart, which is enough for `make` and `cargo` to tell them apart (*measured*). A file that is newer here than one that arrives gets a new time as well. If all files had one and the same time, a generated file that is out of date here, such as a `configure` older than its template, would pass for up to date there, and `make` would not make it again as it does here. The price is that now and then something is built once more than necessary. When a transfer breaks off while the files change places, all of them get new times with the next one.

**When the clock there goes back**, as on a small machine without a clock of its own after a power cut, nobody waits until it has caught up, which could take hours. The host gets a few seconds to ask the network for the time. If that does not help, the guest starts from a fresh copy as with `--fresh`, and one line says why. The same happens at the next use when the clock was set back while a command was running.
