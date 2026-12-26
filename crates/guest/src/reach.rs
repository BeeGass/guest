//! What code in a guest can reach.
//!
//! Every connection of a guest passes one filter, which is given [`CLOSED`]. The proof in
//! `proofs/Addresses.lean` covers all 4,294,967,296 IPv4 addresses: this list leaves exactly those
//! open that the public register calls globally reachable, less multicast, three addresses and one
//! small block that something nearby answers itself. No entry is superfluous.

use std::fmt;
use std::net::{IpAddr, Ipv4Addr};

/// The addresses that share their first `bits` bits with `first`.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Block {
    /// The lowest address in it.
    pub first: Ipv4Addr,
    /// How many bits they share.
    pub bits: u8,
    /// Who is there.
    pub what: &'static str,
}

const PRIVATE: &str = "a private network, at home or in an office";
const EXAMPLES: &str = "only for examples in documentation";

/// The blocks that are closed to every guest, from the lowest address to the highest. On top of them
/// come the addresses of the machine itself, with the networks that they are in.
pub const CLOSED: [Block; 15] = [
    Block::new([0, 0, 0, 0], 8, "this network, which many systems take for themselves"),
    Block::new([10, 0, 0, 0], 8, PRIVATE),
    Block::new([100, 64, 0, 0], 10, "the private network of a carrier, or of Tailscale"),
    Block::new([127, 0, 0, 0], 8, "the machine itself"),
    Block::new([168, 63, 129, 16], 32, "where a server rented from Microsoft gets its settings"),
    Block::new([169, 254, 0, 0], 16, "where a rented server gets its settings and passwords"),
    Block::new([172, 16, 0, 0], 12, PRIVATE),
    Block::new([192, 0, 0, 0], 24, "routers that open ports when they are asked"),
    Block::new([192, 0, 2, 0], 24, EXAMPLES),
    Block::new([192, 88, 99, 0], 24, "an old way into IPv6, which the nearest router answers"),
    Block::new([192, 168, 0, 0], 16, PRIVATE),
    Block::new([198, 18, 0, 0], 15, "speed tests between network devices"),
    Block::new([198, 51, 100, 0], 24, EXAMPLES),
    Block::new([203, 0, 113, 0], 24, EXAMPLES),
    Block::new([224, 0, 0, 0], 3, "multicast and reserved addresses"),
];

impl Block {
    const fn new([a, b, c, d]: [u8; 4], bits: u8, what: &'static str) -> Self {
        Self { first: Ipv4Addr::new(a, b, c, d), bits, what }
    }

    /// How many addresses are in it.
    #[must_use]
    pub const fn size(self) -> u64 {
        1 << (32 - self.bits)
    }

    /// Whether an address is in it.
    #[must_use]
    pub fn has(self, address: Ipv4Addr) -> bool {
        let first = u64::from(self.first.to_bits());
        (first..first + self.size()).contains(&u64::from(address.to_bits()))
    }
}

impl fmt::Display for Block {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{}/{}", self.first, self.bits)
    }
}

/// Whether code in a guest can reach an address.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Answer {
    /// It can.
    Open,
    /// It cannot, because the address is in this block.
    Closed(Block),
    /// It cannot, because guests have no IPv6. With it the other machines at home have public
    /// addresses as well, and nothing would tell them apart from the rest of the world.
    NoIpv6,
}

/// Whether code in a guest can reach an address.
#[must_use]
pub fn answer(address: IpAddr) -> Answer {
    match address {
        IpAddr::V4(address) => {
            CLOSED.into_iter().find(|block| block.has(address)).map_or(Answer::Open, Answer::Closed)
        }
        IpAddr::V6(_) => Answer::NoIpv6,
    }
}

/// The addresses of a name that a guest would try, each once. A guest has no IPv6, so it makes no
/// difference to it that a name has such addresses as well.
#[must_use]
pub fn tried(addresses: impl IntoIterator<Item = IpAddr>) -> Vec<IpAddr> {
    let mut tried = Vec::new();
    for address in addresses {
        if !tried.contains(&address) {
            tried.push(address);
        }
    }
    if tried.iter().any(IpAddr::is_ipv4) {
        tried.retain(IpAddr::is_ipv4);
    }
    tried
}

#[cfg(test)]
mod tests {
    use super::*;

    /// The numbers in the definition that starts like this. It ends at the first blank line.
    fn numbers_after(text: &str, start: &str) -> Vec<Vec<u32>> {
        let from = text.find(start).expect("the definition is there") + start.len();
        let body = text[from..].split("\n\n").next().expect("there is always a first part");
        body.split('⟨')
            .skip(1)
            .map(|entry| {
                let entry = entry.split('⟩').next().expect("there is always a first part");
                entry.split(|c: char| !c.is_ascii_digit()).filter_map(|n| n.parse().ok()).collect()
            })
            .collect()
    }

    #[test]
    fn the_list_is_the_one_that_is_proven() {
        let proof = include_str!("../../../proofs/Addresses.lean");
        let proven = numbers_after(proof, "def denied : List Block := [");
        let ours: Vec<Vec<u32>> = CLOSED
            .iter()
            .map(|b| b.first.octets().into_iter().chain([b.bits]).map(u32::from).collect())
            .collect();
        assert_eq!(ours, proven);
    }

    #[test]
    fn as_many_are_open_as_is_proven() {
        let proof = include_str!("../../../proofs/Addresses.lean");
        let open = (1 << 32) - CLOSED.iter().map(|block| block.size()).sum::<u64>();
        assert!(proof.contains(&format!("0 (2 ^ 32) = {open} := by")), "{open}");
    }

    #[test]
    fn a_block_ends_where_it_should() {
        for (address, open) in [
            ("9.255.255.255", true),
            ("10.0.0.0", false),
            ("10.255.255.255", false),
            ("11.0.0.0", true),
            ("172.15.255.255", true),
            ("172.31.255.255", false),
            ("172.32.0.0", true),
            ("168.63.129.15", true),
            ("168.63.129.16", false),
            ("168.63.129.17", true),
            ("223.255.255.255", true),
            ("224.0.0.0", false),
            ("255.255.255.255", false),
        ] {
            let found = answer(address.parse().expect("an address")) == Answer::Open;
            assert_eq!(found, open, "{address}");
        }
    }

    #[test]
    fn a_guest_takes_the_way_that_it_has() {
        let both =
            ["2606:4700::1", "1.1.1.1", "1.0.0.1", "1.1.1.1"].map(|a| a.parse().expect("one"));
        assert_eq!(tried(both), [both[1], both[2]]);
        assert_eq!(tried([both[0]]), [both[0]]);
    }

    #[test]
    fn there_is_no_way_around_it_with_ipv6() {
        for address in ["2606:4700:4700::1111", "::1", "fd7a:115c:a1e0::1", "::ffff:10.0.0.1"] {
            assert_eq!(answer(address.parse().expect("an address")), Answer::NoIpv6, "{address}");
        }
    }
}
