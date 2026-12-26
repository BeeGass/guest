# For coding agents

[CONTRIBUTING.md](CONTRIBUTING.md) is the full version. This page has what you need first, and what is easy to get wrong.

## What this is

`guest` is a design for throwaway containers on any Linux machine that can be reached over SSH, with models and proofs, and a small program that grows with it. Version 0.1.0 has `guest ask`, `guest pack` and `guest reach`. They look, and change nothing. **Nothing here runs code in a guest yet.** Do not write a page, a message or an example that says otherwise.

## Where things are

| Path | What it is | Checked by |
| --- | --- | --- |
| `crates/guest/src/` | The program. `main.rs` reads the command line, `ask.rs`, `pack.rs` and `reach.rs` have one command each, `room.rs` has the arithmetic of the disks, `json.rs` writes JSON | `cargo test` |
| `crates/guest/src/questions.sh` | What `guest ask` runs on a machine, in any POSIX shell | `shellcheck`, `cargo test` |
| `crates/guest/tests/command_line/` | Runs the finished command, and every example in every Markdown file | |
| `crates/guest/tests/answers/` | What the machines in the examples answer | |
| `models/*.tla`, `models/*.cfg` | The models, and their settings with one switch per rule | `tools/check.sh` |
| `proofs/*.lean` | The theorems. They need Lean only, not Mathlib | `tools/check.sh` |
| `results/checks.tsv` | What the last check reported. `tools/check.sh --record` writes it | |
| `docs/figures/*.svg` | Drawn by `tools/figures`. Never edit them by hand | `cargo run -p figures -- --check` |
| `docs/` | One purpose per page. [The map](docs/README.md) also has the terms | `cargo test`, `nix flake check` |

## Before you call it done

```bash
cargo fmt --all --check
cargo clippy --workspace --all-targets -- -D warnings
cargo test --workspace
cargo run -p figures -- --check
```

When a model, a proof or the script changed, also run `tools/check.sh`, which takes one or two minutes. `nix flake check` runs the four above and also checks links, Markdown, scripts and workflows. It sees only files that Git knows, so `git add` a new one first. `nix develop --command <command>` has every tool.

## Rules

- **The proven list is the list.** The addresses in `crates/guest/src/reach.rs` have to be those in `proofs/Addresses.lean`, and a test compares them. Change the proof first.
- **No rule without a reason.** Every switch in a `.cfg` file has to break a claim when it is off. If it does not, the rule is not needed or a claim is missing.
- **Keep the output, the examples and the tests together.** Changing a message changes the documentation, and `cargo test` names each page that is out of date.
- **No dependencies, no `unsafe`, no `unwrap()` outside tests,** and no attribute that silences a warning.
- **Text from other machines and from file names is not to be trusted.** Take control characters out before it reaches a terminal.
- **Never ask a real machine in a test.** The tests put their own `ssh` in front of the real one.
- **Numbers are repeated in the text.** When the count of rules, theorems, checks or states changes, `rg -n -i "(50|fifty)[* |]+rules|23[* |]+theorems|87 (checks|results)|2,208,958|929,464"` finds them.
- **The newest stable release of everything, by its number.** [Versions](CONTRIBUTING.md#versions) says where each is named, and why TLA+ is at 1.7.4. Do not raise `rust-version`: it is the oldest Rust that works, not the one that is used.
- **Style.** Plain words, British spelling, one line per paragraph in Markdown, no emojis. Comments say why. Lines of code have at most 100 characters.

## Using it from an agent

`--json` gives one line per machine or address, and one object for a folder. The exit code is 0 for yes, 1 for no, and 2 when there is no answer. Every field is in [the reference](docs/commands.md).

```console
$ guest reach --json 192.168.1.1
{"name":"192.168.1.1","address":"192.168.1.1","open":false,"block":"192.168.0.0/16","why":"a private network, at home or in an office"}
```
