//! How much room guests get on a machine.
//!
//! Every guest has a disk of its own, which cannot grow beyond its size. Before anything runs in a
//! guest, all guests in which something runs are counted as if their disks were full, and that has
//! to fit. `proofs/Disk.lean` proves that guests then never take the disk of the machine beyond the
//! limit, however many there are and whatever they write.

/// Never fuller than this share of the disk, in percent.
const FULL: u64 = 80;
/// The least that a guest gets.
const LEAST: u64 = 5_000_000_000;

/// What a disk has for guests. All sizes are in bytes.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Room {
    /// How large the disk of one guest can get. Zero when there is no room for any.
    pub guest: u64,
    /// How many guests of this size can run at the same time.
    pub at_once: u64,
    /// How much of the disk can be used when a run begins, all of it counted.
    pub limit: u64,
    /// How much all guests together can hold when nothing runs in them.
    pub stay: u64,
}

impl Room {
    /// For one guest a tenth of the disk, but at least 5 GB. If that much is not left below the
    /// limit, it gets what is left, as long as that is not less than 5 GB. A quarter of the disk
    /// for all that stay.
    #[must_use]
    pub fn on(disk: u64, used: u64) -> Self {
        let limit = disk / 100 * FULL;
        let left = limit.saturating_sub(used);
        let guest = if left < LEAST { 0 } else { (disk / 10).max(LEAST).min(left) };
        Self { guest, at_once: left.checked_div(guest).unwrap_or(0), limit, stay: disk / 4 }
    }
}

/// Half of the memory of a machine is for all its guests together.
#[must_use]
pub fn memory(all: u64) -> u64 {
    all / 2
}

#[cfg(test)]
mod tests {
    use super::*;

    const GB: u64 = 1_000_000_000;

    #[test]
    fn seven_at_once_on_a_small_server() {
        let room = Room::on(242 * GB, 9 * GB);
        assert_eq!((room.guest, room.at_once), (24_200_000_000, 7));
        assert!(9 * GB + 7 * room.guest <= room.limit);
        assert!(9 * GB + 8 * room.guest > room.limit);
    }

    /// The theorem `three_at_once`: a machine that needs half of its disk has room for three.
    #[test]
    fn three_at_once_on_a_disk_that_is_half_full() {
        for disk in [50 * GB, 242 * GB, 1_000 * GB, 8_000 * GB] {
            assert_eq!(Room::on(disk, disk / 2).at_once, 3, "{disk}");
        }
    }

    #[test]
    fn a_guest_gets_what_is_left_but_not_less_than_it_needs() {
        for (disk, used, guest, at_once) in [
            (20 * GB, 4 * GB, LEAST, 2),
            (1_000 * GB, 750 * GB, 50 * GB, 1),
            (1_000 * GB, 795 * GB, LEAST, 1),
            (1_000 * GB, 796 * GB, 0, 0),
            (1_000 * GB, 900 * GB, 0, 0),
            (4 * GB, 0, 0, 0),
            (0, 0, 0, 0),
        ] {
            let room = Room::on(disk, used);
            assert_eq!((room.guest, room.at_once), (guest, at_once), "{used} of {disk}");
        }
    }
}
