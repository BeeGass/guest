# Trials

On 26 December 2026 a throwaway prototype ran six trials on two Raspberry Pis and a Mac. Both Pis ran containers and small virtual machines from the same packed base. Container builds met the time target on both machines. Two Linux virtual machines recovered after power loss. The trials also uncovered an image cache outside the trial folder and unwanted notifications from the hosts.

> [!IMPORTANT]
> These are measurements of the prototype. Version 0.1.0 of `guest` only inspects machines, folders and addresses. The [acceptance tests](#what-has-to-be-true-at-the-end) still belong to the planned program.

## Machines and method

| Machine | System | Storage | Memory |
| --- | --- | --- | ---: |
| Raspberry Pi 5 | NixOS 26.05, Linux 6.18.65, 16 KiB pages | NVMe, Btrfs | 16 GB |
| Raspberry Pi 4 | NixOS 26.05, Linux 6.18.65, 4 KiB pages | Memory card, ext4 | 4 GB |
| Mac with an M1 Pro | Debian 13 under Lima, Linux 6.12 | A separate virtual disk | 4 GiB for Linux |

All runs used 64-bit ARM. On each Pi the trials shared a limit of half the host's memory, with no swap and idle processor priority. The Pi 4 also limited writes to 12 MB/s. The host ran systemd 260.5 and the prototype brought `systemd-nspawn` 262.2. Its [base](bases.md) held 507 Nix store paths and took 1,489 MiB on disk before packing. The LZ4 file was 680,472,576 bytes.

## 1. A disk in a file

Two containers shared the base. One also used Debian 13 with a layer that removed files. They saw different owners for the same files and kept their own changes across restarts. Both Pis passed 36 checks of the stack, accounts, terminal and limits, including a full disk reached both by writing and by reserving space in one call. Each also passed nine checks of changed paths at startup with the [mount safeguards](reach.md#eight-rules) in place.

### Time to the first command

The clock ran on the host, from the request to start the container until `true` finished. The connection was open and the base and empty disk were in place. Each cell gives the median of ten runs, with the shortest and longest in brackets. This excludes the initial transfer and installation.

| Container | Pi 5 | Pi 4 |
| --- | ---: | ---: |
| Offline | 150.5 ms (128 to 170) | 545 ms (507 to 616) |
| With a network | 154 ms (141 to 174) | 588 ms (553 to 665) |
| Another command, with a network | 5 ms (5 to 33) | 33 ms (25 to 40) |
| Stop, with a network | 210.5 ms (171 to 252) | 308 ms (269 to 349) |

### Build time

Each run unpacked the same archive, built ripgrep 16.0.0 in debug mode with Rust 1.101.0, installed the dependencies of a small React project from a local cache, checked its types, built it with Vite and removed the files. The builds ran offline, in the order disk, folder, folder, disk. The clock included unpacking and removal and stopped before shutdown.

| Machine | ext4 disk in a file | Ordinary folder | Mean time on disk as a share of the folder time |
| --- | ---: | ---: | ---: |
| Pi 5 | 26.713 s, 27.043 s | 27.471 s, 27.336 s | 98.1% |
| Pi 4 | 109.568 s, 108.674 s | 110.915 s, 111.807 s | 98.0% |

Both pairs met the 120% limit for this workload. Two runs per case give little evidence about a speed advantage. On the Pi 5 the host disk also recorded more writes during the file runs, roughly 800 MiB each against 320 MiB for a folder. These counters cover the whole host.

### Space and recovery

| Measure | Pi 5 | Pi 4 |
| --- | ---: | ---: |
| Size the test disk could grow to | 99 GiB | 24 GiB |
| Space taken when new | 5,308 KiB | 4,480 KiB |
| Time to make it | 51 ms | 627 ms |
| Writes in the first 40 seconds at rest | 232 KiB | 232 KiB |
| Normal stop after writing about 800 MB and deleting 200 MB | 376 ms | 3,919 ms |
| Stop when discarding the whole disk | 371 ms | 589 ms |

A copy taken while the disk was mounted carried the ext4 mark. The next start refused that copy and left it intact. Killing the container processes let the host kernel put the original disk away cleanly. Its 50 MiB file survived the restart. The Pi 5 passed 17 checks including path handling. The Pi 4 passed a separate set of 12 recovery and removal checks.

## 2. The network

Both Pis passed 36 container network checks each. DNS, HTTPS, a Git clone and a server on the container's own loopback worked. The tested local and reserved destinations stayed closed, including when the fast rejection routes were absent. The helper refused to start networking when its check of the kernel filter failed. A separate test reported an unavailable name server.

The helper now waits until `pasta` has written its process number. The file appeared early enough for a command to run before the network was ready. [How the filter works](reach.md#the-address-filter).

## 3. Linux without preparation

Two QEMU machines on the Pi 5 started without a Nix installation. Debian 13 ran Linux 6.12 and systemd 257. Ubuntu 24.04.5 ran Linux 6.8 and systemd 255. Each passed the four checks of its group and limits and the five checks after power loss.

The trial cut power to each virtual machine during a run and again during removal of 90,002 files. On the first restart the guest was still there. On the second the cleanup unit deleted 77,386 files on Debian and 72,001 on Ubuntu, then removed the trial programs, folder and unit. Both machines reported zero failed units.

Two network checks need explanation. Debian recorded 33 of 34 passes and Ubuntu 32 of 34. Both returned the expected connections in a different order. The comparison now sorts both lists. Ubuntu also denied unprivileged `ping`. HTTPS worked there once the helper prepared the network namespace for `pasta`.

## 4. Nix in a container

All five environments passed the same 17 checks. A newly installed package survived a restart. Nix built a plan sent from another machine with sandbox fallback disabled. The build saw 63 store paths and had no network. A NixOS service answered, switched to a second version while running and kept that version after another start.

| Measure | Pi 5 | Pi 4 |
| --- | ---: | ---: |
| Add the test package | 403 ms | 518 ms |
| Build the imported plan | 871 ms | 2,796 ms |
| Hand in eight missing service packages | 276 ms | 1,483 ms |
| Start the service until its first answer | 1,115 ms | 3,954 ms |

The container's first process had to mount a second view of `/proc` inside its own namespaces so that Nix could set up its sandbox. A check in the Mac's Linux machine compared permissions on selected entries without writing to them. The extra view still needs a full isolation review. [Decisions](decisions.md).

## 5. A kernel of its own

On both Pis, `crosvm` ran with its sandbox on and Linux 6.18.71 inside. Its main process ran as an ordinary account with empty effective and permitted capability sets and `NoNewPrivileges` set. Its capability bounding set was non-empty. Both hosts logged that core scheduling was unavailable.

Both passed 16 checks of startup, transfers, disk limits and restart. A separate start read all 24 extra packed layers. The same base worked with 4 KiB pages inside and either host page size outside. A normal shutdown froze the disk and left it clean. A forced stop left the mark.

| Measure | Pi 5 | Pi 4 |
| --- | ---: | ---: |
| First command, one offline run | 636 ms | 2,187 ms |
| Disk space before and after deleting a file and trimming | 604 to 4 MiB | 98 to 2 MiB |
| Memory held by the test program | 1,500 MiB | 640 MiB |
| Resident memory of the main VM process during the test and six seconds after it | 1,927 to 464 MiB | 981 to 331 MiB |
| Copy the 223 MiB build archive into the machine | 9.868 s | 34.502 s |
| Unpack, build and remove, one run | 30.720 s | 134.325 s |

The build used 4,096 MiB of configured memory on the Pi 5 and 1,408 MiB on the Pi 4. The Pi 4 took over two seconds to start, and its build alone exceeded 120% of the folder mean. The archive transfer adds to that time. A separate kernel remains an explicit choice.

### A download that ended the machine

Small HTTPS requests worked once the helper set the clock. On the Pi 5 an 8,754,404-byte download then ended `passt` and the virtual machine. Extra heap space made no difference. With the same compiler and flags, `2026_07_16.090d739` failed an assertion in its receive path and `2026_12_23.4f22a85` completed three downloads on each of two fresh starts per Pi. The newer release includes the [upstream fix for that assertion](https://passt.top/passt/commit/?id=2eadb117cec40da4bbcbc80281a1b071be540f0c). All twelve SHA-256 checks matched the [published value for the Node.js 24.0.0 headers](https://nodejs.org/dist/v24.0.0/SHASUMS256.txt).

The new runs checked HTTPS, the active system call filter, host interfaces and routes, and removal of both units. The earlier Pi 5 run checked blocked destinations. Repeating that full list with the newer build on both Pis is still open.

## 6. The Mac

A separate [Lima](https://github.com/lima-vm/lima) home held one low-priority Debian machine with four processors. It ran the container, recovery, network and Nix trials. Median time to the first command was 78 ms offline and 87 ms with a network. After shutdown and deletion, the trial machine, disk, processes, SSH listener, image, temporary build files and six Nix roots were gone. Five distinct trial derivations were removed. The comparison covered the trial's own resources while other work on the Mac continued.

## What cleanup found

The Pi inventories covered mounts, loop devices, units, accounts, modules, network state, folders and Nix roots. The image downloader had created a 48 KiB cache on each host outside the trial folder. Its contents matched the trial image. Both caches were removed along with the trial stores and temporary limits. The design now puts the downloader's cache inside the [removal boundary](removal.md#where-remains-would-hide).

Early test exits triggered host notifications. The launcher was changed to handle expected exits. Both Pis finished with zero failed units. Apart from route lifetimes, the Pi 5 matched its earlier inventory. The Pi 4's own notification service retained six records and an idle group. The prototype needed manual cleanup, so the automatic removal target below remains open.

## What has to be true at the end

The planned `guest check` will repeat the rows marked with a star in about a minute, on any host. It will use two guests of the same folder at the same time, one that stays and one with `--once`, because the end of one must take nothing from the other.

| Measure | Target |
| --- | --- |
| Time from the command to the first output, connection open, nothing to install | 1 s on a Raspberry Pi 5, 2 s on a Raspberry Pi 4 |
| A build on the disk of a guest | At most a fifth longer than in an ordinary folder of the same host |
| What is left after `guest done` * | No file, process, disk, mount, unit, network, link or package more than before, also after 20 guests in a row and after a program that crashed |
| What a hostile sample reaches * | None of: a file outside, the login's own secrets, the services on the host, the router (also by its public address), another machine in the host's network, a virtual machine, Nix's service, `sudo`. The same at a second start, after it has put links in the place of its folders |
| What a program gets that wants the whole disk * | "No space left on device" when the disk of its guest is full (a small one in this test), whether it writes or reserves the space in one call. Outside, no more than that is missing |
| What the host's services notice | One of them still answers within 1 s while a guest uses all it may get. No alarm, also after half an hour on all cores, and with guests that have filled their disks and stay |
| What a project has to add | Nothing, for each of a Python, a Rust, a Node, a Lean and a C project, and for one that asks Git for its version |
| What stays | A guest is there with everything installed after a week and after a restart. A run goes on without a connection, and `guest logs` shows all of its output |
| What leaves by itself | With `--once` nothing is left ten seconds after the result has arrived, and with `--for` ten minutes after the time |
| Power cuts and ended programs | The helper is ended after every one of its steps, and the host once in the middle of each part. Every claim of the models holds afterwards |
| Edits made there | None is deleted before it is on your machine, except a week after the guest has left, and `guest list` names it until then |
| Any machine | All of this from a Mac to both Raspberry Pis, from one of them to the other, on one itself, on a Debian and an Ubuntu that were not prepared, and in the Mac's Linux machine |

Each promise in [Reach](reach.md) and [Removal](removal.md) gets a test that fails when the promise is taken away, for example without the address filter.

## Order of work

Everything here belongs to the job. The order only says what comes first, so that each step can be used and tested.

1. The six prototype trials, recorded above.
2. Files, plain runs, removal, and the check that nothing is left.
3. Several hosts, results, `guest logs`, `--keep-running`, ports, edits that come back, `--once` and `--for`.
4. Hosts that were not prepared, and the Mac.
5. `--on`.
6. `--service`.
7. Flakes and `--checks`.
8. `--own-kernel`.
9. The measures above, with their numbers in the README.
