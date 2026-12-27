# Changelog

Everything that one can notice, newest first. Each line has its date, and version numbers follow [Semantic Versioning](https://semver.org/).

## Unreleased

- 2026-12-26 -- Gave each parallel model check its own temporary folder so that TLC can read a complete copy of each standard module.
- 2026-12-26 -- Recorded the [six prototype trials](docs/design/trials.md), including container and virtual machine timings, power loss, network failures and cleanup. Updated the design with the results.
- 2026-12-26 -- Corrected the Pi examples and test answers to the NixOS 26.05 version the machines reported.

## 0.1.0 (2026-12-26)

The design is written down, and the parts in which a mistake is hard to see are checked by machines. The program does what needs no trust: it looks, and changes nothing.

- 2026-12-26 -- `guest ask` says whether machines can have guests, how many and how large, and what is missing where they cannot.
- 2026-12-26 -- `guest pack` says what would travel from a project, and which files with passwords and keys stay at home.
- 2026-12-26 -- `guest reach` says whether code in a guest could connect to an address, and lists the blocks that are closed.
- 2026-12-26 -- The design: how a run works, what a guest may use and reach, and how it is removed so that nothing is left.
- 2026-12-26 -- Six models in TLA+ with 50 rules, and 23 theorems in Lean. `tools/check.sh` repeats all 87 checks.
