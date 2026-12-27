# Contributing

Four things help most right now:

- **A machine on which `guest ask` is wrong.** [Report it](https://github.com/BeeGass/guest/issues/new?template=machine.yml) with the output of `guest ask --json`.
- **A password or key that `guest pack` would send**, or something harmless that it keeps at home. [Say what kind of file](https://github.com/BeeGass/guest/issues/new?template=problem.yml) it is, and leave out what is in it.
- **An argument against a [decision](docs/design/decisions.md)**, or a way to break a [promise](README.md#what-comes-next) that no model knows. If it is a hole that somebody could use, [report it privately](SECURITY.md).
- **A result of one of the six [trials](docs/design/trials.md)** from a machine of yours.

For anything larger than a correction, please [open an issue](https://github.com/BeeGass/guest/issues/new/choose) first, so that no work is lost. Be kind, and argue about the matter. GitHub's [community guidelines](https://docs.github.com/en/site-policy/github-terms/github-community-guidelines) apply here too.

## Set up

With [Nix](https://nixos.org/download/) every tool is there, in the right version:

```bash
git clone https://github.com/BeeGass/guest
cd guest
nix develop
```

If Nix complains about an experimental feature, add the line `experimental-features = nix-command flakes` to `~/.config/nix/nix.conf`. Without Nix:

| To change | You need |
| --- | --- |
| the program or a figure | [rustup](https://rustup.rs), which fetches the version in `rust-toolchain.toml` by itself, and Git |
| a proof | [elan](https://github.com/leanprover/elan), which fetches the version in `lean-toolchain` by itself |
| a model | [Java](https://adoptium.net), [`tla2tools.jar`](https://github.com/tlaplus/tlaplus/releases/tag/v1.7.4) of TLA+ 1.7.4, and a command `tlc` that runs `java -XX:+UseParallelGC -cp /full/path/to/tla2tools.jar tlc2.TLC "$@"` |

## Check a change

| Changed | Run |
| --- | --- |
| Anything, with Nix | `nix flake check` |
| The program or the documentation, without Nix | `cargo fmt --all --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo test --workspace` |
| A model, a proof or `tools/check.sh` | `tools/check.sh --record`, then `cargo run -p figures` |
| A figure | `cargo run -p figures`, and look at both versions of it |

`nix flake check` builds the package, runs all tests, looks for figures that are out of date, and checks the formatting and every link between pages. `tools/check.sh` repeats all 87 checks of the design. It takes one or two minutes with two at a time, and `tools/check.sh 4` runs four.

## Change a rule of the design

A rule is a switch, and it has to be worth having: without it, one of the claims of its model breaks.

1. Add the switch to the model, for example in `models/Run.tla`, and set it to `TRUE` in `models/Run.cfg` below the line `\* Rules`. If it guards something that no claim says yet, add the claim.
2. Give it a row in [models/README.md](models/README.md): its name, what it says, and what happens without it.
3. Run `tools/check.sh --record`. It fails when a claim breaks with all rules, or when none breaks without this one.
4. Run `cargo run -p figures`, and correct the numbers in the text: `rg -n -i "(50|fifty)[* |]+rules|87 (checks|results)|2,208,958|929,464"` finds them.
5. Explain it on the page of [the design](docs/design/README.md) that it belongs to.

A theorem goes into a file in `proofs/`, with a row in [proofs/README.md](proofs/README.md) and a line `#print axioms` at the end of the file. It may have no `sorry` and no axioms of its own.

## Versions

Everything is at its newest stable release and named by its number, so that it is the same on every machine:

| What | Where it is named |
| --- | --- |
| Rust | `rust-toolchain.toml`, which rustup, Nix and the workflows read |
| Lean | `lean-toolchain`, which elan reads |
| TLA+, Java and every other tool | `flake.lock`, which names one state of [nixpkgs](https://github.com/NixOS/nixpkgs) |
| What the workflows use | the files in `.github/workflows/`, each action with its commit |

Once a week, Dependabot proposes whatever is newer, all in one pull request. A release can take some weeks to get into nixpkgs, and then it comes with that. Dependabot does not know Lean, so a workflow opens an issue when there is a new one.

Two of them look old and are not. TLA+ stays at 1.7.4, because the files of 1.8.0 are still replaced with every change to it, although GitHub calls it the latest. And `rust-version` in `Cargo.toml` is not the Rust that is used here, but the oldest one with which the program can be installed from its source. A check makes sure that this is true.

## Change the documentation

- One page has one purpose, which [the map](docs/README.md) names: a tutorial, a how-to, a reference or an explanation.
- A block marked `console` with a line that begins with `$ guest` is run by a test, and its output has to be true. It runs in the example project that [examples.rs](crates/guest/tests/command_line/examples.rs) makes, with the machines in [answers](crates/guest/tests/answers/README.md).
- What does not work yet is called planned. What was not measured is not given as a number, and [how sure something is](docs/README.md#how-sure-something-is) has a word for each case.
- One paragraph is one line, however long. Plain words, and the [terms](docs/README.md#terms) as they are defined.

## Pull requests

`main` is protected. Changes get there through a pull request:

- All checks pass, together with what is on `main` by then.
- [The maintainer](.github/CODEOWNERS) approves it. After a new commit that has to be done again.
- Every conversation is resolved.
- It becomes one commit. The title of the pull request is its first line: `type(scope): what it does`, at most 72 characters, for example `fix(ask): find erofs when it is built into the kernel`. Types are `feat`, `fix`, `docs`, `test`, `refactor`, `perf`, `build`, `ci` and `chore`.
- What one can notice gets a line in [CHANGELOG.md](CHANGELOG.md) below "Unreleased", with its date.

Commits do not have to be signed, because GitHub signs the one that ends up on `main`. Only the maintainer can push to it directly, and nobody can rewrite or delete what is there, move the tag of a release, or replace its files.

What you contribute is under the [MIT licence](LICENSE), like everything else here.

### What gets in

- The program has no dependencies and no `unsafe`, and stays small enough to read. A dependency needs a good reason.
- Version 0.1.0 only looks. Keep measurements from the [prototype trials](docs/design/trials.md) distinct from results for the released program.
- A mistake that is corrected gets a test that would have found it.

## Make a release

For the maintainer:

1. Change the version in `Cargo.toml` and `CITATION.cff`, and run `cargo check`, which writes it to `Cargo.lock`.
2. In `CHANGELOG.md`, give what is below "Unreleased" a heading of its own, such as `## 0.2.0 (2027-01-31)`.
3. When both are on `main`, run `gh workflow run release.yml`. It tests and builds the program for Linux and macOS, on ARM and x86, and publishes it with those lines of the changelog.
4. Try it: `nix run github:BeeGass/guest/v0.2.0 -- --version`.

A release cannot be changed afterwards. A mistake in one is corrected by the next.
