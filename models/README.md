# Models

Six models in [TLA+](https://lamport.azurewebsites.net/tla/tla.html): five for the parts of the design in which the order of steps matters, and one for a way that was not taken. The model checker goes through every order in which the steps can happen, with a power cut or an ended program in between, and looks for one that breaks a claim. [Verification](../docs/verification.md) explains how that is used and what it does not show.

Every rule in a model is a switch. If nothing breaks without it, the design does not need it. That is how each rule below earned its place, and how others were dropped. `../tools/check.sh` switches them all off, one after the other.

"Here" is your machine, with the project. "There" is the host, on which the code runs. Every guest has a disk of its own there, which is one file on the disk of the host.

| Model | About | Claims |
| --- | --- | --- |
| [`Life.tla`](Life.tla) | How guests come and go | `NothingLeft`, `NothingTaken`, `SaidIsTrue` |
| [`Run.tla`](Run.tla) | One guest and the commands in it | `AtMostOnce`, `NeverStranded`, `NeverOnDamagedFiles`, `NeverForNothing`, `NeverKeptWaiting`, `SaidIsTrue`, `NeverLost`, `NoGhost`, and in the end `Answered` and `Goes` |
| [`Edits.tla`](Edits.tla) | A file that changes on both sides | `NothingLost` |
| [`Hands.tla`](Hands.tla) | Who changed a file | `EditStays`, `ResultsStay`, `NoFalseAlarm` |
| [`Builds.tla`](Builds.tla) | Old results | `NeverStale`, `NeverStuck` |
| [`OneStore.tla`](OneStore.tla) | The way that was not taken | `NothingLeft`, `NothingTaken` |

## Life

Two guests on one host share a downloaded image and a package of the host's own store, the base. The claims: whatever is there belongs to a guest that is there (`NothingLeft`), a guest in which something runs has everything it needs (`NothingTaken`), and what was said to be gone stays gone (`SaidIsTrue`). They hold on hosts that were prepared for guests (`Life-prepared.cfg`) and on others, where the program that cleans up has to be brought along. The names of files may reach the disk in any order.

| Rule | What happens without it |
| --- | --- |
| `LinkFirst`: protect a package of the host first, then look whether it is there | Nix's cleanup deletes it between the look and the link |
| `OneAtATime`: looking and naming, and moving aside, exclude each other | A removal finds that nobody uses an image, another guest begins to use it, and it is taken away |
| `FlushImage`: an image gets its name only when its content is on the disk | After a power cut the image has all its files and nothing in them, and looks whole |
| `MoveFirst`: a removal first moves the folder aside, in one step | A removal that a power cut interrupted leaves a guest with half its files, and it is used again |
| `FlushLast`: "nothing is left" is said only when the disk knows it | After a power cut the guest is back |
| `CleanAtStart`: the host throws away what was interrupted when it starts | It stays for good |
| `CleanerFirst`: the program that does this is on the disk before anything else | A power cut leaves files, and nobody who would delete them |
| `CleanerLast`: it goes only when everything else is gone from the disk | The same, at the other end |

## Run

A request to start a command comes over a connection that can break just before the answer, and is then sent again. Both machines can lose their power, and any program can be ended, as often as one likes. The list of started commands is kept in memory and goes with the guest. The disk of the guest is attached for the first command and put away after the last one, and the next command can come at any moment in between.

| Rule | What happens without it |
| --- | --- |
| `Remember`: a command on the list of started ones is never started again, also when its record is gone already | A repeated request that was still waiting starts it a second time |
| `OnlyThisList`: a request names the list for which it was made, and starts nothing when that list is gone | A power cut or the removal of the guest took the list, and the repeated request starts the command a second time |
| `JoinUnderLock`: joining the container, putting its disk away and removing the guest exclude each other | A command is started in a container that has just ended |
| `MarkInUse`: the disk carries a mark as long as it is attached | After a power cut the next command works with damaged files |
| `LookBeforeAttach`: the mark is read before the disk is attached | Attaching the disk repairs it and takes the mark away, so nobody ever finds one, and the same happens |
| `FlushThenClear`: the mark goes only when everything on it has reached the disk of the host | The same, when the power fails shortly after the end |
| `WriteOutFirst`: everything is written while the disk is attached, not while it is detached | A command that comes in this moment has to wait until the files of the last one are written |
| `TakeOver`: a command that comes before that takes the disk over as it is | It is attached a second time while the first is still being written, and that damages it |
| `CountCut`: a command that did not end by itself gets a result that says so | It looks as if it were still running |
| `SaveFirst`: here, a result is on the disk before it is shown | One saw "passed", and after a power cut on both sides the record says "cut" |
| `KeepUntilSaved`: there, a result goes only when it is safe here | It is lost when your machine loses its power in between |
| `AWeekAtMost`: or when your machine has not come back for a week | Something is left there for good |

The last one is about what happens in the end, and is checked with two failures (`Run-ends.cfg`): whoever waits gets an answer, and a guest made with `--once` leaves, whether somebody waits or not.

## Edits

One file is edited or deleted here and changed there, by hand or by a command, also in the middle of a transfer, before a power cut, and by a program that has had it open for a long time. The guest can be removed at any moment, and then its disk goes too. `NothingLost`: every version that nobody has replaced or deleted on purpose can still be found. This does not depend on knowing who changed the file.

| Rule | What happens without it |
| --- | --- |
| `SwapThenLook`: the new file changes places with the old one, and then the old one is looked at | An edit saved between the look and the replacement is gone |
| `DeleteAside`: a file that was deleted here is moved aside there, and then it is looked at | The same, between the look and the deletion |
| `SetAside`: an old one that did not come from here is set aside | An edit is gone when the project here has changed too |
| `OpenCounts`: so is one that a program still has open for writing, whatever is in it | The program writes into a file that has just been deleted |
| `KeepAfterCut`: so is everything a power cut left there | An edit is gone because the guest starts from the beginning |
| `EndFirst`: a removal ends whatever runs in the guest, and only then looks at the files | An edit is saved after the look, and goes with the disk |
| `KeepEdits`: it copies what is not here yet onto the disk of the host | It is gone with the guest |
| `KeepFirst`: and the guest goes only when that copy is safe there | A power cut takes the copy, and the guest has gone already |
| `SameHere`: a file that is taken over into the project is treated the same way here | What was changed here in the meantime is gone |

## Hands

An edit made by hand in a shell there stays until the project here changes too (`EditStays`). What a command did goes with the next transfer, but files that never came from here stay (`ResultsStay`). A file does not say who wrote it, so that is worked out from looking at the files twice, and from whether a shell did anything in between. What a command did counts as an edit only when a shell did something at the same time (`NoFalseAlarm`), and never because one is merely open.

The files are read while everything goes on. So a look takes three steps: the clocks of the shells, the files, and the clocks once more.

| Rule | What happens without it |
| --- | --- |
| `RememberSent`: it is noted there which version came from here | An edit made there is replaced by the very version it was made from |
| `OnlyWhatCame`: a file that is not here is deleted there only if it came from here | Everything a build has made goes with the next transfer |
| `LookAtEnd`: the files are looked at when a shell ends | An edit made in it passes for the work of a command, and is replaced |
| `LookAtStart`: and when one begins | What a command did before that counts as an edit, and stays when it should go |
| `LookAtRuns`: and when a command begins, and when it ends | The same, because the shell was used at some time before the command |
| `AskTheKernel`: a shell that has used no processor time since the last look has changed nothing | The same, because a shell is open |
| `ClockBefore`: that is counted from a moment before the files were read in the last look | An edit saved just after that passes for the work of a command, and is replaced |
| `ClockAfter`: and up to a moment after they have been read in this one | The same, with an edit saved just before |

## Builds

Tools such as `make` and `cargo` build a thing again when something it is made of has a later time. Python only asks whether the whole second and the size are still the same: a file of the same size that arrived in the same second was not noticed (*measured*). `make` tells apart two times that differ by a billionth of a second (*measured*). So the model is checked with tools of both kinds, and also with a project that contains a file which is generated from another one and can be out of date. Files here change at any time, also back to what they were before, a transfer can break off, and the clock there can be set back at any moment. `NeverStale`: when a build has ended, the program is made of the files as they are. `NeverStuck`: nobody waits longer than until the next second.

| Rule | What happens without it |
| --- | --- |
| `StampOnArrival`: a file gets a time from there when it arrives, not the one it has here | An older file that was copied here never gets built |
| `KeepOrder`: the times are given in the order that they have here, and a file that is newer here than one that arrives gets a new one as well | A generated file that is out of date here passes for up to date there |
| `AllAgain`: after a transfer that broke off, all files get new times | Two such transfers leave the files in the wrong order, the next one finds nothing missing, and the same happens |
| `TimeMovesOn`: no file arrives in the second in which something last happened in the guest. A command does not have to wait | An edit has the same time as the last result, and does not get built |
| `WaitForRun`: no file changes while a command is running | The compiler has read the old file and writes its result after the edit arrived |
| `StartAfresh`: after a power cut in the middle, what was built goes, and all files come again | A damaged result looks newer than what it was made from |
| `NoticeSetBack`: the same when the clock was set back while a command was running | A new part looks older than the old program that contains it, which then passes for finished |
| `DoNotWait`: the same when the clock was set back since, instead of waiting until it has caught up | After a power cut without a network, a small machine without a clock of its own could make one wait for hours |

## OneStore

Here the packages of a guest go into the host's own store and are taken out again. It works, but only with five rules, and two of them depend on details inside Nix. That is why a guest has a store of its own.

| Rule | What happens without it |
| --- | --- |
| `NameAll`: a guest names every package it uses, not only the missing ones | The host gets a new system, Nix's cleanup runs, and the guest has lost a package |
| `NameFirst`: it names them before Nix starts | After a power cut nobody knows where half a package came from |
| `MoveAside`: a removal moves the names aside instead of deleting them | A removal that was interrupted has forgotten what it still had to delete |
| `TakePartial`: a removal also takes packages of which only a part was written | They stay |
| `CleanAtStart`: what a power cut interrupted is removed at the next start | It stays |

## Checking one by hand

```bash
cd models
tlc -workers 2 -deadlock Run.tla                        # all rules: nothing breaks
sed 's/  TakeOver = TRUE/  TakeOver = FALSE/' Run.cfg > /tmp/Run.cfg
tlc -deadlock -config /tmp/Run.cfg Run.tla              # without one: the shortest way to the damage
```

The second one ends with a list of numbered states. Each differs from the one before it by one step, and the last one breaks the claim that is named above the list.
