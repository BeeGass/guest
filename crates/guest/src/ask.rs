//! Whether a machine can have guests.
//!
//! The machine is asked over SSH, by a small script that only reads and needs no root. Everything
//! that a guest needs beyond what is looked for here comes along with it.

use std::fmt;
use std::io::{self, Read, Write};
use std::process::{Command, Stdio};

use crate::json::Json;
use crate::room::{self, Room};

const QUESTIONS: &str = include_str!("questions.sh");
const KIB: u64 = 1024;
/// Far more than any machine has to say, greetings included.
const LONGEST_ANSWER: u64 = 1024 * KIB;

/// What a machine says about itself. What it does not say is empty, zero or `None`.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct Facts {
    /// The kernel's name: `Linux`, or `Darwin` on a Mac.
    pub system: String,
    /// The kernel's version, as it is written there.
    pub kernel: String,
    /// The kind of processor.
    pub machine: String,
    /// The name of the system.
    pub os: String,
    /// The size of a page of memory, in bytes.
    pub page: u64,
    /// The version of systemd, if it runs the machine.
    pub systemd: Option<u64>,
    /// The login is root, or there is `sudo`.
    pub root: bool,
    /// How many separate sets of accounts the kernel allows.
    pub accounts: u64,
    /// What the kernel can limit for a group of processes.
    pub groups: Vec<String>,
    /// The parts of the kernel that were found, of those that guests need.
    pub parts: Vec<String>,
    /// The kernel can run virtual machines.
    pub kvm: bool,
    /// All the memory, in bytes.
    pub memory: u64,
    /// The disk under `/var/lib` and how much of it is used, in bytes.
    pub disk: Option<(u64, u64)>,
}

/// Why nothing is known about a machine.
#[derive(Debug)]
pub enum Error {
    /// A program that is needed for asking does not start.
    Start(&'static str, io::Error),
    /// SSH did not get there. It has said why itself.
    Unreachable,
    /// Something answered, but not with facts.
    NoAnswer,
}

impl fmt::Display for Error {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Start(program, error) => write!(f, "cannot start {program}: {error}"),
            Self::Unreachable => f.write_str("cannot be reached over SSH"),
            Self::NoAnswer => f.write_str("does not answer the questions"),
        }
    }
}

impl std::error::Error for Error {}

/// Asks a machine. `here` is the one on which this runs, and every other name goes to SSH.
///
/// # Errors
///
/// When the machine cannot be reached, or does not answer.
pub fn ask(machine: &str) -> Result<Facts, Error> {
    let (program, mut command) = if machine == "here" {
        ("sh", Command::new("sh"))
    } else {
        let mut ssh = Command::new("ssh");
        ssh.arg("-T");
        // What somebody has set up for longer visits is in the way here.
        for option in ["ConnectTimeout=10", "RemoteCommand=none", "ClearAllForwardings=yes"] {
            ssh.args(["-o", option]);
        }
        // Without `--` a name that begins with a dash would be an option.
        ssh.args(["--", machine, "sh"]);
        ("ssh", ssh)
    };
    let mut child = command
        .arg("-s")
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
        .map_err(|error| Error::Start(program, error))?;
    if let Some(mut stdin) = child.stdin.take() {
        // When this fails, the other end has gone, and what it has said instead is looked at below.
        let _ = stdin.write_all(QUESTIONS.as_bytes());
    }
    let mut answers = Vec::new();
    if let Some(stdout) = child.stdout.take() {
        // If it never stops talking, it loses its listener here, and with that it ends.
        let _ = stdout.take(LONGEST_ANSWER).read_to_end(&mut answers);
    }
    let status = child.wait().map_err(|error| Error::Start(program, error))?;
    match status.code() {
        Some(0) => Facts::read(&String::from_utf8_lossy(&answers)).ok_or(Error::NoAnswer),
        Some(255) if program == "ssh" => Err(Error::Unreachable),
        // Half of the answers would look like a machine that lacks the other half.
        _ => Err(Error::NoAnswer),
    }
}

impl Facts {
    /// Reads the answers. Lines that are none, such as a greeting, are passed over.
    #[must_use]
    pub fn read(answers: &str) -> Option<Self> {
        let mut facts = Self::default();
        for line in answers.lines() {
            let Some((question, answer)) = line.split_once('\t') else { continue };
            // This ends up in a terminal here, and must not be able to steer it.
            let answer: String = answer.chars().filter(|c| !c.is_control()).collect();
            let answer = answer.trim();
            let number = || answer.parse::<u64>().unwrap_or(0);
            match question {
                "system" => facts.system = answer.to_owned(),
                "kernel" => facts.kernel = answer.to_owned(),
                "machine" => facts.machine = answer.to_owned(),
                "os" => facts.os = answer.to_owned(),
                "page" => facts.page = number(),
                "systemd" => facts.systemd = answer.parse().ok(),
                "root" => facts.root = answer == "yes",
                "accounts" => facts.accounts = number(),
                "groups" => facts.groups = answer.split(' ').map(str::to_owned).collect(),
                "part" => facts.parts.push(answer.to_owned()),
                "kvm" => facts.kvm = answer == "yes",
                "memory" => facts.memory = number().saturating_mul(KIB),
                "disk" => {
                    facts.disk = answer.split_once(' ').and_then(|(size, used)| {
                        let bytes = |n: &str| n.parse::<u64>().ok()?.checked_mul(KIB);
                        Some((bytes(size)?, bytes(used)?))
                    });
                }
                _ => {}
            }
        }
        (!facts.system.is_empty()).then_some(facts)
    }

    /// Whether the kernel is this version or a later one.
    fn kernel_from(&self, major: u32, minor: u32) -> bool {
        let mut numbers = self.kernel.split(|c: char| !c.is_ascii_digit()).map(str::parse::<u32>);
        let mut next = || numbers.next().and_then(Result::ok).unwrap_or(0);
        (next(), next()) >= (major, minor)
    }

    /// How much room it has for guests.
    #[must_use]
    pub fn room(&self) -> Option<Room> {
        self.disk.map(|(size, used)| Room::on(size, used))
    }

    /// What the machine lacks. When this is empty, it can have guests.
    #[must_use]
    pub fn missing(&self) -> Vec<String> {
        if self.system != "Linux" {
            return vec!["Linux: guests share the kernel of the machine they are on".to_owned()];
        }
        let mut missing = Vec::new();
        let mut need = |there: bool, what: &str| {
            if !there {
                missing.push(what.to_owned());
            }
        };
        need(self.kernel_from(5, 19), "Linux 5.19 or newer, for layers with accounts of their own");
        // Before that, the kernel only reads packed folders whose blocks are as large as its pages.
        need(
            self.page <= 4096 || !self.kernel_from(5, 19) || self.kernel_from(6, 8),
            "Linux 6.8 or newer, because its pages of memory are larger than 4 KB",
        );
        need(self.systemd.is_some(), "systemd as the first process");
        need(self.root, "sudo, or a login as root");
        need(self.accounts > 0, "separate accounts for containers (user.max_user_namespaces)");
        for group in ["cpu", "io", "memory", "pids"] {
            let there = self.groups.iter().any(|g| g == group);
            need(there, &format!("limits for groups of processes (cgroup v2: {group})"));
        }
        for (part, what) in [
            ("loop", "files that are used as disks"),
            ("erofs", "packed folders"),
            ("overlay", "folders in layers"),
        ] {
            let there = self.parts.iter().any(|p| p == part);
            need(there, &format!("{part}, the part of the kernel for {what}"));
        }
        need(
            self.room().is_none_or(|room| room.at_once > 0),
            "room: 5 GB for a guest, with the disk still below 80%",
        );
        missing
    }

    /// The same for programs.
    #[must_use]
    pub fn json(&self, machine: &str) -> Json {
        let missing = self.missing();
        let disk = self.disk.zip(self.room()).map_or(Json::Nothing, |((size, used), room)| {
            Json::Object(vec![
                ("size", Json::Number(size)),
                ("used", Json::Number(used)),
                ("limit", Json::Number(room.limit)),
                ("guest", Json::Number(room.guest)),
                ("at_once", Json::Number(room.at_once)),
                ("stay", Json::Number(room.stay)),
            ])
        });
        Json::Object(vec![
            ("machine", Json::text(machine)),
            ("can", Json::Flag(missing.is_empty())),
            ("missing", Json::List(missing.into_iter().map(Json::Text).collect())),
            ("system", Json::text(&self.system)),
            ("kernel", Json::text(&self.kernel)),
            ("os", Json::text(&self.os)),
            ("processor", Json::text(&self.machine)),
            ("page", Json::Number(self.page)),
            ("systemd", self.systemd.map_or(Json::Nothing, Json::Number)),
            ("memory", Json::Number(room::memory(self.memory))),
            ("disk", disk),
            ("own_kernel", Json::Flag(self.kvm)),
        ])
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// What a Raspberry Pi 4 with a memory card answers.
    const SMALL: &str = include_str!("../tests/answers/pi4");

    fn facts(answers: &str) -> Facts {
        Facts::read(answers).expect("these are answers")
    }

    #[test]
    fn a_small_server_can_have_seven_guests() {
        let facts = facts(SMALL);
        assert_eq!(facts.missing(), Vec::<String>::new());
        let room = facts.room().expect("it has a disk");
        assert_eq!((room.guest / 1_000_000_000, room.at_once), (24, 7));
        assert!(facts.json("pi4").to_string().starts_with(r#"{"machine":"pi4","can":true,"#));
    }

    #[test]
    fn what_is_missing_is_named() {
        for (there, instead, named) in [
            ("6.18.65", "5.10.0-28-arm64", "Linux 5.19"),
            ("systemd\t260\n", "", "systemd"),
            ("root\tyes\n", "", "sudo"),
            ("accounts\t15206", "accounts\t0", "user.max_user_namespaces"),
            (" io ", " ", "cgroup v2: io"),
            ("part\terofs\n", "", "erofs"),
            ("9080000", "190000000", "room"),
            ("system\tLinux", "system\tDarwin", "Linux"),
        ] {
            let missing = facts(&SMALL.replace(there, instead)).missing();
            assert_eq!(missing.len(), 1, "{named}: {missing:?}");
            assert!(missing[0].contains(named), "{named}: {missing:?}");
        }
    }

    #[test]
    fn large_pages_need_a_newer_kernel() {
        let large = SMALL.replace("page\t4096", "page\t16384");
        for (kernel, count) in
            [("6.18.65", 0), ("6.8.0", 0), ("6.6.31+rpt-rpi-2712", 1), ("5.10.0", 1)]
        {
            assert_eq!(facts(&large.replace("6.18.65", kernel)).missing().len(), count, "{kernel}");
        }
    }

    #[test]
    fn an_answer_cannot_steer_the_terminal() {
        let facts = facts("system\tLinux\nos\tNice\u{1b}]0;title\u{7}\u{9b}31m\n");
        assert_eq!(facts.os, "Nice]0;title31m");
    }

    #[test]
    fn a_greeting_alone_is_no_answer() {
        assert_eq!(Facts::read("Welcome!\nThis account is not available.\n"), None);
    }
}
