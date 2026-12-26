//! How full a host gets when more and more guests run at the same time.

use guest::room::Room;

use crate::svg::{Font, Line, Picture, Theme};

const GB: f64 = 1e9;
/// A Raspberry Pi 4 that starts from a memory card, as in `crates/guest/tests/answers/pi4`.
const DISK: u64 = 242_000_000_000;
const USED: u64 = 9_000_000_000;

const LEFT: f64 = 72.0;
const RIGHT: f64 = 632.0;
const TOP: f64 = 100.0;
const BOTTOM: f64 = 350.0;
const GUESTS: f64 = 12.0;

/// Where a number of guests and a share of the disk are in the figure.
fn at(guests: f64, share: f64) -> (f64, f64) {
    (LEFT + (RIGHT - LEFT) * guests / GUESTS, BOTTOM - (BOTTOM - TOP) * share)
}

pub fn draw(theme: &'static Theme) -> String {
    let room = Room::on(DISK, USED);
    assert_eq!(room.at_once, 7, "the title says so");
    let title = "Seven guests run, the eighth waits";
    let about = format!(
        "How full a disk of {:.0} GB gets when every guest fills its own {:.0} GB. Computed for a \
         Raspberry Pi 4 that uses {:.0} GB itself.",
        DISK as f64 / GB,
        room.guest as f64 / GB,
        USED as f64 / GB
    );
    let mut picture = Picture::new(theme, (880, 410), title, &about);
    picture.heading(title, &about);
    let (ink, quiet) = (Font::new(13.0, theme.ink), Font::new(12.0, theme.quiet));

    for fifths in 0..=5 {
        let share = f64::from(fifths) / 5.0;
        let line = Line::new(if fifths == 0 { theme.edge } else { theme.grid }, 1.0);
        picture.line(&[at(0.0, share), at(GUESTS, share)], &line);
        let y = at(0.0, share).1 + 4.0;
        picture.text((LEFT - 10.0, y), &format!("{}%", fifths * 20), quiet.end());
    }
    for guests in (0..=12).step_by(2) {
        let x = at(f64::from(guests), 0.0).0;
        picture.text((x, BOTTOM + 20.0), &guests.to_string(), quiet.middle());
    }
    let middle = at(GUESTS / 2.0, 0.0).0;
    let below = "guests that want to run at the same time";
    picture.text((middle, BOTTOM + 41.0), below, quiet.middle());

    let limit = room.limit as f64 / DISK as f64;
    let line = Line::new(theme.quiet, 1.5).dashed();
    picture.line(&[at(0.0, limit), at(GUESTS, limit)], &line);
    let (x, y) = at(0.0, limit);
    picture.text((x + 8.0, y - 8.0), "beyond 80%, no run begins", quiet);

    let full = |guests: f64| (USED as f64 + guests * room.guest as f64) / DISK as f64;
    let most = room.at_once as f64;
    let bursts = (DISK - USED) as f64 / room.guest as f64;
    let (turn, burst) = (at(most, full(most)), at(bursts, 1.0));
    let end = at(GUESTS, full(most));
    picture.line(&[turn, burst], &Line::new(theme.orange, 2.0));
    picture.line(&[at(0.0, full(0.0)), turn, end], &Line::new(theme.blue, 2.0));
    picture.dot(burst, 5.0, theme.orange);
    picture.dot(turn, 5.0, theme.blue);

    let label = RIGHT + 16.0;
    picture.text((label, end.1 + 2.0), "Every guest counts as full", ink.bold());
    picture.text((label, end.1 + 19.0), "from its first command on", quiet);
    picture.text((label, burst.1 + 2.0), "Only what is written counts", ink.bold());
    picture.text((label, burst.1 + 19.0), "the tenth guest fills the disk", quiet);
    picture.finish()
}
