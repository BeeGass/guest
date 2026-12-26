//! What was measured before anything was built, and changed the design.

use crate::rules::count;
use crate::svg::{Font, Picture, Theme};

/// Two ways to do something, and what each of them costs.
struct Pair {
    title: &'static str,
    about: &'static str,
    unit: &'static str,
    usual: (&'static str, u64),
    ours: (&'static str, u64),
}

const PAIRS: [Pair; 3] = [
    Pair {
        title: "A kernel of its own",
        about: "programs for it, on 64-bit ARM",
        unit: "MB",
        usual: ("QEMU, the usual choice", 1614),
        ours: ("crosvm", 108),
    },
    Pair {
        title: "The history comes along",
        about: "Git data of a large project",
        unit: "MB",
        usual: ("everything there ever was", 81),
        ours: ("all commits, today's contents", 14),
    },
    Pair {
        title: "A service that leaks memory",
        about: "until a Raspberry Pi has restarted it",
        unit: "s",
        usual: ("with a soft limit below the hard one", 57),
        ours: ("with the hard limit alone", 8),
    },
];

pub fn draw(theme: &'static Theme) -> String {
    let title = "Measured before anything was built";
    let about =
        "Each of these numbers decided something. The blue one is the way the design takes.";
    let mut picture = Picture::new(theme, (880, 258), title, about);
    picture.heading(title, about);
    let (ink, quiet) = (Font::new(13.0, theme.ink), Font::new(12.0, theme.quiet));
    for (i, pair) in PAIRS.iter().enumerate() {
        let left = 24.0 + 288.0 * i as f64;
        picture.text((left, 102.0), pair.title, ink.bold());
        picture.text((left, 120.0), pair.about, quiet);
        let rows = [(pair.usual, theme.edge), (pair.ours, theme.blue)];
        for (row, ((name, value), colour)) in rows.into_iter().enumerate() {
            let top = 140.0 + 52.0 * row as f64;
            let width = 180.0 * value as f64 / pair.usual.1 as f64;
            picture.text((left, top + 10.0), name, quiet);
            // Square where it begins, round where it ends.
            picture.block((left, top + 17.0), (width, 14.0), 4.0, colour);
            picture.block((left, top + 17.0), (width.min(6.0), 14.0), 0.0, colour);
            let number = format!("{} {}", count(value), pair.unit);
            picture.text((left + width + 8.0, top + 28.5), &number, ink);
        }
    }
    picture.finish()
}
