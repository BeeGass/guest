//! A map of all IPv4 addresses, and which of them a guest can reach.

use guest::reach::{Block, CLOSED};

use crate::rules::count;
use crate::svg::{Font, Line, Picture, Theme};

/// Who is behind each closed block, in the order of the list, in a few words.
const WHO: [&str; 15] = [
    "this network",
    "private networks",
    "carriers, Tailscale",
    "the host itself",
    "settings at Microsoft",
    "settings of rented servers",
    "private networks",
    "routers that open ports",
    "examples",
    "an old way into IPv6",
    "private networks",
    "speed tests",
    "examples",
    "examples",
    "multicast and reserved",
];

const LEFT: f64 = 24.0;
const TOP: f64 = 104.0;
const SIDE: f64 = 480.0;
/// Text on orange, which is as bright on a dark page as on a light one.
const DARK: &str = "#191919";
/// The map has this many addresses along each side.
const ALL: u32 = 1 << 16;

/// The place of an address on a Hilbert curve, which keeps neighbours together.
fn place(address: u32) -> (u32, u32) {
    let (mut x, mut y, mut rest, mut side) = (0, 0, address, 1);
    while side < ALL {
        let right = 1 & (rest / 2);
        let down = 1 & (rest ^ right);
        if down == 0 {
            if right == 1 {
                (x, y) = (side - 1 - x, side - 1 - y);
            }
            (x, y) = (y, x);
        }
        (x, y) = (x + side * right, y + side * down);
        rest /= 4;
        side *= 2;
    }
    (x, y)
}

/// The corner and the size of a block on the map, in pixels. A block with an even number of common
/// bits is a square, and one with an odd number is two of them side by side.
fn area(block: Block) -> ((f64, f64), (f64, f64)) {
    let first = block.first.to_bits();
    let bits = u32::from(block.bits);
    let square = 1_u32 << (16 - bits.div_ceil(2));
    let corner = |address| {
        let (x, y) = place(address);
        (x / square * square, y / square * square)
    };
    let (a, b) = (corner(first), corner(first | ((1_u64 << (32 - bits)) - 1) as u32));
    let scale = SIDE / f64::from(ALL);
    let size = |a: u32, b: u32| f64::from(a.abs_diff(b) + square) * scale;
    let at = (LEFT + f64::from(a.0.min(b.0)) * scale, TOP + f64::from(a.1.min(b.1)) * scale);
    (at, (size(a.0, b.0), size(a.1, b.1)))
}

pub fn draw(theme: &'static Theme) -> String {
    let closed: u64 = CLOSED.iter().map(|block| block.size()).sum();
    let open = (1 << 32) - closed;
    let share = (open as f64 / 2_f64.powi(32) * 1000.0).round() / 10.0;
    let title = "A guest reaches the internet, and nothing nearby";
    let about = format!(
        "Blue is open: {} of {} IPv4 addresses, {share}%. Orange is closed. \
         Proven for each of them.",
        count(open),
        count(1 << 32)
    );
    let mut picture = Picture::new(theme, (880, 608), title, &about);
    picture.heading(title, &about);
    let quiet = Font::new(12.0, theme.quiet);

    picture.text((LEFT, TOP - 9.0), "0.0.0.0", quiet.mono());
    picture.text((LEFT + SIDE, TOP - 9.0), "255.255.255.255", quiet.mono().end());
    picture.block((LEFT, TOP), (SIDE, SIDE), 0.0, theme.wash);
    // One square of this grid holds the addresses with the same first number.
    for i in 1..16 {
        let along = SIDE / 16.0 * f64::from(i);
        let line = Line::new(theme.page, 1.0);
        picture.line(&[(LEFT + along, TOP), (LEFT + along, TOP + SIDE)], &line);
        picture.line(&[(LEFT, TOP + along), (LEFT + SIDE, TOP + along)], &line);
    }

    for (i, (block, who)) in CLOSED.into_iter().zip(WHO).enumerate() {
        let number = i + 1;
        let ((x, y), (w, h)) = area(block);
        let (x, y) = (x + w / 2.0, y + h / 2.0);
        if w >= 14.0 {
            picture.block(
                (x - w / 2.0 + 0.5, y - h / 2.0 + 0.5),
                (w - 1.0, h - 1.0),
                0.0,
                theme.orange,
            );
            let font = Font::new(12.0, DARK).bold().middle();
            picture.text((x, y + 4.5), &number.to_string(), font);
        } else if number != 9 {
            // Too small to be seen. The ninth is where the eighth is, as far as the map can tell.
            picture.dot((x, y), 4.0, theme.orange);
            let font = Font::new(12.0, theme.ink).bold();
            match number {
                7 | 10 => picture.text((x, y - 9.0), &number.to_string(), font.middle()),
                8 => picture.text((x - 9.0, y + 4.5), "8, 9", font.end()),
                11 | 12 => picture.text((x - 9.0, y + 4.5), &number.to_string(), font.end()),
                _ => picture.text((x + 9.0, y + 4.5), &number.to_string(), font),
            }
        }
        let line = TOP + 32.0 * (i as f64 + 0.5) + 4.5;
        let font = Font::new(12.0, theme.ink).bold().end();
        picture.text((548.0, line), &number.to_string(), font);
        picture.text((560.0, line), &block.to_string(), Font::new(12.0, theme.ink).mono());
        picture.text((694.0, line), who, quiet);
    }
    picture.finish()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_curve_never_jumps() {
        for address in (0..1 << 16).chain((1 << 31) - 5..(1 << 31) + 5) {
            let (a, b) = (place(address), place(address + 1));
            assert_eq!(a.0.abs_diff(b.0) + a.1.abs_diff(b.1), 1, "{address}");
        }
        assert_eq!((place(0), place(u32::MAX)), ((0, 0), (ALL - 1, 0)));
    }

    #[test]
    fn a_block_is_as_large_as_its_share() {
        for block in CLOSED {
            let (_, (w, h)) = area(block);
            let share = w * h / (SIDE * SIDE);
            let expected = block.size() as f64 / 2_f64.powi(32);
            assert!((share / expected - 1.0).abs() < 1e-9, "{block}");
        }
    }
}
