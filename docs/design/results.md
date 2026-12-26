# What comes back

> [!NOTE]
> This is how guests will work. Version 0.1.0 does none of it yet.

## Output

From one host exactly as in a local terminal, with colours and progress bars. From several, each line begins with the name of its host, and a table comes at the end:

```text
pi5  passed        4.1 s    310 MB memory
pi4  failed (1)   19.8 s    295 MB memory    guest logs pi4
```

The results of the last 20 runs of a project stay on your machine, in `~/.local/state/guest/`.

## Ports

When something inside starts to listen, the same port opens on your machine, or the next free one, and the address is printed. It is reachable from your machine only. Ports from 32768 on are usually random ones. They are only listed, and `--port` opens one. The connection goes through SSH into the container, so on the host itself nothing is reachable from the network.

After `--keep-running`, a small process stays on your machine and holds the connection and the ports until the run ends. If your machine has slept and the connection is gone, that process ends without asking for a security key, and `guest logs pi5` opens the ports again.

## Files and edits

- **Files you ask for.** `guest bring pi5 dist/` puts them into `.guest/pi5/` in the project, which is added to the project's private ignore list (`.git/info/exclude`).
- **Edits made by hand in a shell** stay there for the next run, and one line says so. When the shell ends they are copied to your machine, next to the results of the run, and `guest` asks whether to take them over into the project. A file that has changed here in the meantime is set aside, not overwritten (*proven*).
- **Files that a command changed**, such as a lock file or what a formatter did, are copied here with the result, and the next run starts from the version here again. `guest bring` takes them over.
- **Edits on both sides.** The next run gets the version from here, and the other one goes into `.guest/<host>/`. The same goes for a file that was edited there and deleted or renamed here. `--fresh` always means the version here.
- **After a power cut there in the middle of a run**, the guest starts from the beginning with the project as it is here. Whatever differed from it on the old disk is copied out first, as in a removal, and comes back with the remark that it may be damaged. If that is more than 1 GB, or the old disk cannot be read any more, it is kept as a whole for a week, and named.
- **Large files.** Up to 50 MB are copied by themselves. Above that, `guest` names them and waits for `guest bring`.
