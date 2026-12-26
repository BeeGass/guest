# Proofs

Six files in [Lean 4](https://lean-lang.org), for what holds for any number of guests, edits and files, or for every address there is. They need nothing but Lean itself, in the version that [`lean-toolchain`](../lean-toolchain) names. No proof has a gap, and none uses more than Lean's three usual axioms (`propext`, `Classical.choice`, `Quot.sound`).

This prints which axioms each theorem of a file needs, and nothing else:

```bash
lean proofs/Addresses.lean
```

| File | Theorem | What it says |
| --- | --- | --- |
| [`Guests.lean`](Guests.lean) | `nothing_left` | Whatever is on a prepared host belongs to a guest that is there, for any number of guests and images, and with a power cut possible after every step |
| | `nothing_taken` | A guest in which something runs has all it needs, whatever happens to the others |
| | `said_is_true` | What was said to be gone stays gone, also after a power cut |
| | `can_run` | None of this is empty: a guest can get to the point where something runs in it |
| [`Edits.lean`](Edits.lean) | `nothing_lost` | Every version that nobody has replaced or deleted on purpose can still be found, for any number of edits, transfers, power cuts, removals and new guests, also when the disk gets the list of what came from here earlier or later than the files |
| | `nothing_half_done` | No transfer stays half done |
| [`Builds.lean`](Builds.lean) | `never_stale` | When a build has ended, its result is made of the files as they are, for any number of files made from each other in any way, also when commands build only a part, are interrupted, or change and delete files, and after transfers that broke off. It takes for granted that the clock there is not set back. That case is only in the model, [`Builds.tla`](../models/Builds.tla) |
| | `can_build` | Something can be built at all |
| [`Disk.lean`](Disk.lean) | `stays_below` | When every guest in which something runs counts as full, guests never take the host's disk beyond the limit, for any number of them, whatever they write and however fast. Only the host itself can |
| | `without_promise` | Counting only what guests have written so far is not enough: any number of runs can begin while their disks are still empty, and then fill them, without any bound |
| | `three_at_once` | A host that needs no more than half of its disk for itself has room for three guests of a tenth each at the same time |
| [`Layers.lean`](Layers.lean) | `view_map` | Giving other owners to each layer of an image and then stacking them shows the same as giving other owners to the finished stack, which the kernel can only do since Linux 7.3. So one stored image serves any number of guests |
| | `never_shared` | Two guests never have an account in common |
| | `not_the_machines` | And none with the accounts of the host itself, which are below 65,536 |
| | `any_numbers` | What is stored never has one of these numbers in it, so a guest can get others at every start |
| [`Addresses.lean`](Addresses.lean) | `allowed_iff` | For all 4,294,967,296 addresses: a guest reaches exactly those that the [public register](https://www.iana.org/assignments/iana-ipv4-special-registry) calls globally reachable, without multicast, three addresses and one small block that something nearby answers itself |
| | `all_needed` | No entry of the list is superfluous |
| | `private_networks`, `the_host_itself`, `tailnet`, `rented_server` | What that means: private networks, the host's own services, Tailscale, and the two places where a rented server gets its settings are out of reach |
| | `public_names` | The public name server that guests ask is not |
| | `how_many` | 3,702,258,431 addresses are open |

The [program](../crates/guest) uses the list of addresses and the sizes from here, and its tests compare the two.
