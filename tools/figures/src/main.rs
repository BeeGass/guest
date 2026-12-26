//! Draws the figures of this repository from what was checked, so that none of them can be out of
//! date without anybody noticing.
//!
//! `cargo run -p figures` writes them to `docs/figures/`, each for a light and a dark page. With
//! `--check` it writes nothing, and fails when one of them is not as it should be.

mod addresses;
mod disk;
mod measured;
mod overview;
mod rules;
mod svg;

use std::path::Path;
use std::process::ExitCode;
use std::{env, fs, io};

use svg::THEMES;

/// All figures, with the names of their files.
fn draw(checks: &[rules::Check]) -> Vec<(String, String)> {
    THEMES
        .iter()
        .flat_map(|theme| {
            [
                ("overview", overview::draw(theme)),
                ("rules", rules::draw(theme, checks)),
                ("addresses", addresses::draw(theme)),
                ("disk", disk::draw(theme)),
                ("measured", measured::draw(theme)),
            ]
            .map(|(name, figure)| (format!("{name}-{}.svg", theme.name), figure))
        })
        .collect()
}

fn main() -> io::Result<ExitCode> {
    let root = Path::new(env!("CARGO_MANIFEST_DIR")).join("../..");
    let checks = rules::read(&fs::read_to_string(root.join("results/checks.tsv"))?);
    let folder = root.join("docs/figures");
    let only_check = env::args().any(|arg| arg == "--check");
    let mut code = ExitCode::SUCCESS;
    for (name, figure) in draw(&checks) {
        let path = folder.join(&name);
        if !only_check {
            fs::write(path, figure)?;
        } else if fs::read_to_string(path).ok().as_ref() != Some(&figure) {
            eprintln!("docs/figures/{name} is out of date: cargo run -p figures");
            code = ExitCode::FAILURE;
        }
    }
    Ok(code)
}
