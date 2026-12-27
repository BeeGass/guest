//! Container start times from the trials and the measurements behind three design choices.

use crate::rules::count;
use crate::svg::{Font, Line, Picture, Theme};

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

/// The median and the two extremes of ten starts, on one scale for both machines.
fn starts(picture: &mut Picture) {
    let theme = picture.theme;
    let ink = Font::new(13.0, theme.ink);
    let quiet = Font::new(12.0, theme.quiet);
    let x = |ms: f64| 219.0 + ms * 0.63;
    let grid = Line::new(theme.grid, 1.0);
    for tick in (0..=700).step_by(100) {
        let at = x(f64::from(tick));
        picture.text((at, 91.0), &tick.to_string(), quiet.middle());
        picture.line(&[(at, 102.0), (at, 236.0)], &grid);
    }
    picture.text((24.0, 91.0), "Host", quiet);
    picture.text((92.0, 91.0), "Network", quiet);
    picture.text((748.0, 91.0), "Median", quiet.end());
    picture.text((856.0, 91.0), "Range", quiet.end());
    let times = [
        ("Pi 5", "Off", 128, 150.5, 170),
        ("Pi 5", "On", 141, 154.0, 174),
        ("Pi 4", "Off", 507, 545.0, 616),
        ("Pi 4", "On", 553, 588.0, 665),
    ];
    for (i, (host, network, low, median, high)) in times.into_iter().enumerate() {
        let y = 118.0 + i as f64 * 34.0;
        picture.text((24.0, y + 4.5), host, ink.bold());
        picture.text((92.0, y + 4.5), network, ink);
        let ends = [(x(f64::from(low)), y), (x(f64::from(high)), y)];
        picture.line(&ends, &Line::new(theme.blue, 4.0));
        picture.dot((x(median), y), 5.0, theme.blue);
        picture.text((748.0, y + 4.5), &median.to_string(), ink.mono().end());
        picture.text((856.0, y + 4.5), &format!("{low} to {high}"), quiet.mono().end());
    }
}

pub fn draw(theme: &'static Theme) -> String {
    let title = "Container starts in the prototype";
    let about = "Milliseconds until the first command finished, with the base and disk ready. \
                 Each dot marks the median of ten starts.";
    let mut picture = Picture::new(theme, (880, 474), title, about);
    picture.heading(title, about);
    starts(&mut picture);
    picture.line(&[(24.0, 254.0), (856.0, 254.0)], &Line::new(theme.grid, 1.0));
    picture.text((24.0, 289.0), "Three earlier measurements", Font::new(17.0, theme.ink).bold());
    let (ink, quiet) = (Font::new(13.0, theme.ink), Font::new(12.0, theme.quiet));
    for (i, pair) in PAIRS.iter().enumerate() {
        let left = 24.0 + 288.0 * i as f64;
        picture.text((left, 318.0), pair.title, ink.bold());
        picture.text((left, 336.0), pair.about, quiet);
        let rows = [(pair.usual, theme.edge), (pair.ours, theme.blue)];
        for (row, ((name, value), colour)) in rows.into_iter().enumerate() {
            let top = 356.0 + 52.0 * row as f64;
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
