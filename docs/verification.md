# Verification

The design makes promises that are hard to test: that a command never starts twice, that no edit is lost, that nothing is left. Each of them can break only when a connection fails, a program ends or the power goes at one certain moment. A test would have to hit that moment. So the promises were checked differently, before anything was built: with models that try every moment, and with proofs that cover every case.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="figures/rules-dark.svg">
  <img alt="Six models with fifty rules. Each dot is a rule, placed at the number of steps after which something breaks without it, between 3 and 14. With all rules nothing breaks in up to 929,464 states." src="figures/rules-light.svg">
</picture>

## How to read the figure

A **model** describes the steps of one part of the design, for example how a guest is removed. The model checker goes through every order in which they can happen, with a power cut or an ended program in between, and looks for one that breaks a claim. With all rules, there is none. The numbers on the right say how many different states it has seen.

Then each rule is switched off by itself, and the steps to a broken claim are counted, on the shortest way there is. Only for the one rule about what happens in the end can there be a shorter way than the one that was found. If nothing breaks without a rule, the design does not need it, and it is gone. The ones that are left are all needed, and [the page next to the models](../models/README.md) says for each what happens without it.

Half of these ways are nine steps long or longer. Few people find such a thing by thinking, and a test almost never hits it.

A **proof** says the same for any number of guests or files, or for every address there is. [The page next to the proofs](../proofs/README.md) lists all of them.

## What it changed

| Question | What came out | What the design does now |
| --- | --- | --- |
| Can packages come into the host's store and leave without a trace? | Yes, with five rules, two of them about the inside of Nix | The host's store is only read |
| Does a removal need a list of what belongs to a guest? | No. A list can be lost, or come from another version | Everything carries the number of its guest |
| How long do other guests wait for a removal? | For a few renames | Nothing is deleted while others wait |
| Does it matter in which order the disk gets the changes? | Not for the removal. It holds in any order | Nothing is assumed about it |
| Can a command start twice? | Yes, in three ways: when a repeated request is still waiting while the record of the run is deleted, when a power cut there takes the record, and, without any failure, when the guest leaves and takes the list of its runs along | A request names the list for which it was made, and starts nothing when that list is gone. This needs no flush |
| What if a command comes while the last files are still being written? | Attaching the disk a second time damages it, and an earlier rule started the whole guest over for nothing | The command takes the disk over as it is |
| Does the mark on a disk show that the power failed? | Only before the disk is attached, because that takes the mark away | It is read first |
| Can an edit get lost in a transfer? | Yes: when it is saved between the comparison and the replacement, when the file was deleted or renamed here, and when a program there still has the old file open | The two files change places first, what was deleted here is moved aside first, and what is still open is kept |
| And when a guest is removed? | Yes: when something still runs while the files are looked at, and when the power fails before the copy is safe | The removal ends everything first, and the disk goes last |
| Does one have to know who changed a file? | Not in order to keep it. But without looking when shells and commands begin and end, an edit made by hand is replaced, or the work of a command passes for an edit | The files are compared at all four moments, and the kernel is asked which shells did anything, before and after |
| What may be deleted there because it is not here? | Only what came from here. Otherwise everything that a build has made goes with the next transfer | A list says what came from here |
| Can an old build result pass for a new one? | Yes, in seven ways: when a file keeps the time that it has here, when files arrive in another order than they have here, when an edit arrives in the same second as the last result, when files arrive while a command is running, when two transfers break off, when the clock is set back in the middle of a build, and after a power cut | An edit arrives in a later second, files keep their order, and all of them get new times after a broken transfer. A clock that was set back is noticed, and the guest starts afresh instead of waiting |
| Do guests fill the disk of the host? | Yes, without any bound, if only that is counted which they have written so far | A guest that runs counts as if its disk were full |
| Does the list of closed addresses have gaps? | It had four: the block with the address at which routers open ports when asked (192.0.0.0/24), 0.0.0.0/8, 198.18.0.0/15 and 240.0.0.0/4 | It is complete, and has no entry too many |
| Can guests share an image although each has accounts of its own? | Yes, if each layer is changed before they are stacked | An image is stored once |
| Who removes the program that cleans up? | Two removals at the same time could take it away too early | Whoever goes last looks again first |
| Where does the disk have to be flushed? | At five points. A command waits for one of them, and only for the mark that ext4 writes anyway | Nothing else is flushed, and never the whole disk |

## Repeat it

```bash
nix develop --command tools/check.sh
```

Without Nix you need `lean` and `tlc`, and [Contributing](../CONTRIBUTING.md#set-up) says how to get both. Then `tools/check.sh` alone does it. It takes about a minute and a half on a laptop with two checks at a time, and `tools/check.sh 4` runs four.

It reports 87 results: 6 models that hold in 8 settings, 50 rules without which something breaks, 6 cases that the models are about and that do come up, and 23 theorems without a gap. With `--record` they go to [`results/checks.tsv`](../results/checks.tsv), from which the figure above is drawn. The same runs for [every change](https://github.com/BeeGass/guest/actions).

## What this does not show

- **The program.** Proven is how it should work. Its steps will follow those of the models, and a test will end it after every single step and check the same claims on real files.
- **What the models take for granted.** Renaming and exchanging files is one step, also on the disk. When the same file is renamed twice, the disk learns of it in that order. Nothing else is assumed about the order, and a file can have its name on the disk and not its content. A flush covers what it is asked for: the file of an image, the folders in which something was deleted, or everything on the disk of one guest. What was flushed stays. What a program wrote and had not reached the disk when the power failed is gone, and no claim is about it. The kernel holds the disk of a guest to its size. Its file system, ext4, writes the mark before the disk can be used, and takes it away only when everything else is written (*theirs*, the source of Linux 6.18). Whoever changes a file uses processor time, and the kernel counts it for the group. Nix never deletes what a link protects. systemd ends all processes of a group.
- **Tools that look at whole seconds only.** All files of a transfer arrive in the same second, so such a tool cannot see that a generated file that came along is out of date. `make` and `cargo` look more closely, and Python compares a file only with its own result.
- **Sizes.** `Run.tla` is checked with two commands and two requests at a time, and what has to happen in the end with one command and two failures. `Life.tla` is checked with two guests on hosts that were not prepared, `Hands.tla` with four versions, two shells and two commands, and `Builds.tla`, in which the clock can be set back, with three files, two versions and three seconds. There is no proof for more.

One such assumption turned out to be wrong in a review, namely that a file takes no more space than was written. It is gone, together with everything that rested on it.
