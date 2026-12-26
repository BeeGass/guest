//! What happens when a rule is switched off, for every rule of every model.

use std::collections::BTreeMap;

use crate::svg::{Font, Line, Picture, Theme};

/// One line of `results/checks.tsv`.
#[derive(Debug)]
pub struct Check {
    pub kind: String,
    /// The settings that were checked. What comes before a dash is the model.
    pub part: String,
    pub steps: Option<u32>,
    pub states: Option<u64>,
}

/// Reads the table that `tools/check.sh --record` writes.
pub fn read(table: &str) -> Vec<Check> {
    let mut checks = Vec::new();
    for line in table.lines().skip(1) {
        let fields: Vec<&str> = line.split('\t').collect();
        if let [kind, part, _, _, _, steps, states] = fields[..] {
            let (kind, part) = (kind.to_owned(), part.to_owned());
            checks.push(Check {
                kind,
                part,
                steps: steps.parse().ok(),
                states: states.parse().ok(),
            });
        }
    }
    checks
}

/// The models, and what each of them is about.
const MODELS: [(&str, &str); 6] = [
    ("Life", "Guests come and go"),
    ("Run", "A command and its result"),
    ("Edits", "A file changes on both sides"),
    ("Hands", "Who changed a file"),
    ("Builds", "Old build results"),
    ("OneStore", "One store for all: not taken"),
];

const LEFT: f64 = 270.0;
const STEP: f64 = 28.0;
const TOP: f64 = 96.0;
const ROW: f64 = 62.0;

/// 1234567 as 1,234,567.
pub fn count(number: u64) -> String {
    let digits = number.to_string();
    let mut text = String::new();
    for (i, digit) in digits.chars().enumerate() {
        if i > 0 && (digits.len() - i).is_multiple_of(3) {
            text.push(',');
        }
        text.push(digit);
    }
    text
}

pub fn draw(theme: &'static Theme, checks: &[Check]) -> String {
    let rules = checks.iter().filter(|check| check.kind == "rule").count();
    let title = format!("Each of the {rules} rules is needed");
    let about = "A dot is a rule. It sits where something breaks, counted in steps, when only this \
                 rule is switched off.";
    let mut picture = Picture::new(theme, (880, 536), &title, about);
    picture.heading(&title, about);
    let (ink, quiet) = (Font::new(13.0, theme.ink), Font::new(12.0, theme.quiet));
    let bottom = TOP + ROW * MODELS.len() as f64;

    for steps in [0_u32, 5, 10, 15] {
        let x = LEFT + STEP * f64::from(steps);
        picture.line(&[(x, TOP), (x, bottom)], &Line::new(theme.grid, 1.0));
        picture.text((x, bottom + 20.0), &steps.to_string(), quiet.middle());
    }
    let middle = LEFT + STEP * 7.5;
    picture.text((middle, bottom + 41.0), "steps until something breaks", quiet.middle());
    picture.text((856.0, TOP - 10.0), "with all rules, nothing breaks in", quiet.end());

    for (row, (model, what)) in MODELS.into_iter().enumerate() {
        let y = TOP + ROW * (row as f64 + 0.5);
        let taken = model != "OneStore";
        picture.text((24.0, y - 3.0), what, ink.bold());
        picture.text((24.0, y + 14.0), &format!("models/{model}.tla"), quiet.mono());

        let of_model = |check: &&Check| check.part.split('-').next() == Some(model);
        let states: u64 = checks.iter().filter(of_model).filter_map(|check| check.states).sum();
        picture.text((856.0, y + 5.0), &format!("{} states", count(states)), ink.end());

        let mut stacks: BTreeMap<u32, u32> = BTreeMap::new();
        for check in checks.iter().filter(of_model).filter(|check| check.kind == "rule") {
            *stacks.entry(check.steps.unwrap_or(0)).or_default() += 1;
        }
        for (steps, height) in stacks {
            for i in 0..height {
                let up = (f64::from(i) - f64::from(height - 1) / 2.0) * 13.0;
                let at = (LEFT + STEP * f64::from(steps), y + up);
                picture.dot(at, 5.0, if taken { theme.blue } else { theme.edge });
            }
        }
    }
    picture.finish()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn every_model_has_a_row() {
        let checks = read(include_str!("../../../results/checks.tsv"));
        for check in checks.iter().filter(|check| check.kind != "proof") {
            let model = check.part.split('-').next();
            assert!(MODELS.iter().any(|(name, _)| Some(*name) == model), "{}", check.part);
            assert!(check.kind == "model" || check.steps.is_some_and(|steps| steps <= 16));
        }
    }
}
