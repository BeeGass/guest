//! The command line of `guest`.

use std::env;
use std::fmt::Write as _;
use std::io::{self, IsTerminal, Write as _};
use std::net::{IpAddr, ToSocketAddrs};
use std::os::unix::ffi::OsStrExt;
use std::path::Path;
use std::process::ExitCode;

use guest::ask;
use guest::json::Json;
use guest::pack::Pack;
use guest::reach::{self, Answer};
use guest::room;

const HELP: &str = "\
A place for your code on another machine, for as long as it needs it.

This version looks and changes nothing. It tells you what to expect before you let anybody in:

  guest ask <machine>...            can it have guests, how many, and how large
  guest pack [folder]               what would travel there, and what stays at home
  guest reach <address or name>...  whether code in a guest can reach it
  guest reach --list                all addresses that are closed to guests

  <machine> is a name from ~/.ssh/config, user@server, or `here`.

Options:
  --json         one line for programs instead of a text for people
  --list, -0     with `pack`: only the paths, one per line or with a zero after each
  --help, --version

It ends with 0 for yes, with 1 for no, and with 2 when there is no answer.
Running code on another machine is designed, and not built yet:
https://github.com/BeeGass/guest
";

/// These belong to the version that runs code.
const LATER: [&str; 6] = ["again", "list", "logs", "bring", "done", "check"];

/// What this version answers, and how.
#[derive(Debug, Default, PartialEq, Eq)]
struct Options {
    json: bool,
    list: bool,
    zero: bool,
    names: Vec<String>,
}

fn main() -> ExitCode {
    match run(env::args_os().skip(1).map(|arg| arg.to_string_lossy().into_owned()).collect()) {
        Ok(true) => ExitCode::SUCCESS,
        Ok(false) => ExitCode::from(1),
        Err(said) => {
            remark(&said);
            ExitCode::from(2)
        }
    }
}

fn run(mut args: Vec<String>) -> Result<bool, String> {
    if args.is_empty() || args.iter().any(|arg| arg == "--help" || arg == "-h") {
        return print(HELP);
    }
    let command = args.remove(0);
    match command.as_str() {
        "ask" => ask_machines(&options(args)?),
        "pack" => show_pack(&options(args)?),
        "reach" => show_reach(&options(args)?),
        "--version" | "-V" | "version" => print(concat!("guest ", env!("CARGO_PKG_VERSION"), "\n")),
        "help" => print(HELP),
        option if option.starts_with('-') => {
            Err(format!("there is no option {option}; see guest --help"))
        }
        later => Err(format!(
            "this version cannot {} yet; see guest --help",
            if LATER.contains(&later) {
                format!("do `{later}`")
            } else {
                format!("run anything on {later}")
            }
        )),
    }
}

fn options(args: Vec<String>) -> Result<Options, String> {
    let mut options = Options::default();
    for arg in args {
        match arg.as_str() {
            "--json" => options.json = true,
            "--list" => options.list = true,
            "-0" => options.zero = true,
            option if option.starts_with('-') => {
                return Err(format!("there is no option {option} here; see guest --help"));
            }
            _ => options.names.push(arg),
        }
    }
    Ok(options)
}

/// Writes a text. When nobody reads it to its end, as with `head`, that is no mistake.
fn print(text: impl AsRef<[u8]>) -> Result<bool, String> {
    let mut out = io::stdout().lock();
    match out.write_all(text.as_ref()).and_then(|()| out.flush()) {
        Err(error) if error.kind() != io::ErrorKind::BrokenPipe => {
            Err(format!("cannot write: {error}"))
        }
        _ => Ok(true),
    }
}

/// Says something that is not the answer. If that cannot be written either, there is nobody left to
/// tell.
fn remark(said: &str) {
    // Git can have more than one line to say.
    let said: Vec<_> = said.lines().map(harmless).collect();
    let _ = writeln!(io::stderr(), "guest: {}", said.join("\n"));
}

/// Green for yes and red for no, in a terminal whose owner has nothing against it.
fn answer(yes: bool, text: &str) -> String {
    let plain =
        !io::stdout().is_terminal() || env::var_os("NO_COLOR").is_some_and(|no| !no.is_empty());
    if plain {
        text.to_owned()
    } else {
        format!("\u{1b}[{}m{text}\u{1b}[0m", if yes { 32 } else { 31 })
    }
}

/// Bytes in the unit that suits them: 950 bytes, 4.1 kB, 310 MB, 8.0 GB.
fn size(bytes: u64) -> String {
    let (mut unit, mut units) = (1, ["kB", "MB", "GB", "TB"].into_iter());
    let mut name = "bytes";
    while bytes / unit >= 1000 {
        let Some(next) = units.next() else { break };
        (unit, name) = (unit * 1000, next);
    }
    let (whole, tenth) = (bytes / unit, bytes % unit * 10 / unit);
    if unit > 1 && whole < 10 {
        format!("{whole}.{tenth} {name}")
    } else {
        format!("{whole} {name}")
    }
}

/// A text that cannot steer the terminal, whoever has written it.
fn harmless(text: &str) -> String {
    text.replace(char::is_control, "?")
}

fn shown(path: &Path) -> String {
    harmless(&path.to_string_lossy())
}

/// 1234567 as 1,234,567.
fn count(number: usize) -> String {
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

fn ask_machines(options: &Options) -> Result<bool, String> {
    if options.names.is_empty() {
        return Err("which machine? For example: guest ask here".to_owned());
    }
    let width = options.names.iter().map(String::len).max().unwrap_or(0);
    let (mut all, mut failed) = (true, false);
    for machine in &options.names {
        let name = harmless(machine);
        let facts = match ask::ask(machine) {
            Ok(facts) => facts,
            Err(error) => {
                remark(&format!("{name}: {error}"));
                failed = true;
                continue;
            }
        };
        let missing = facts.missing();
        all &= missing.is_empty();
        if options.json {
            print(format!("{}\n", facts.json(machine)))?;
            continue;
        }
        let verdict = if missing.is_empty() { "can have guests" } else { "cannot have guests yet" };
        let mut lines = vec![format!("{name:width$}  {}", answer(missing.is_empty(), verdict))];
        let mut add = |line: String| lines.push(format!("{:width$}  {line}", ""));
        let about =
            [format!("{} {}", facts.system, facts.kernel), facts.os.clone(), facts.machine.clone()];
        add(about.into_iter().filter(|part| !part.is_empty()).collect::<Vec<_>>().join(", "));
        for what in &missing {
            add(format!("missing  {what}"));
        }
        if let Some(((all, used), room)) = facts.disk.zip(facts.room()) {
            let mut line = format!("disk     {}, {} used", size(all), size(used));
            if room.at_once > 0 {
                let (guest, at_once) = (size(room.guest), room.at_once);
                let _ = write!(line, ": {guest} for one guest, {at_once} at the same time");
            }
            add(line);
        }
        if facts.memory > 0 {
            add(format!("memory   {} for all guests together", size(room::memory(facts.memory))));
        }
        if facts.system == "Linux" {
            let own = if facts.kvm {
                "a guest can have one of its own"
            } else {
                "shared with every guest"
            };
            add(format!("kernel   {own}"));
        }
        print(format!("{}\n", lines.join("\n")))?;
    }
    if failed { Err("not every machine has answered".to_owned()) } else { Ok(all) }
}

fn show_pack(options: &Options) -> Result<bool, String> {
    let folder = match options.names.as_slice() {
        [] => ".",
        [folder] => folder,
        _ => return Err("one folder at a time".to_owned()),
    };
    let folder = Path::new(folder);
    let pack = Pack::of(folder).map_err(|error| error.to_string())?;
    for said in &pack.remarks {
        remark(&format!("Git says: {said}"));
    }
    if options.list || options.zero {
        // As bytes, because a name can be anything but text. A terminal gets something harmless.
        let end = if options.zero { b'\0' } else { b'\n' };
        let clean = !options.zero && io::stdout().is_terminal();
        let mut list = Vec::new();
        for file in &pack.files {
            if clean {
                list.extend_from_slice(shown(&file.path).as_bytes());
            } else {
                list.extend_from_slice(file.path.as_os_str().as_bytes());
            }
            list.push(end);
        }
        return print(list);
    }
    if options.json {
        let left = pack.left.iter().map(|left| {
            Json::Object(vec![
                ("path", Json::text(left.path.display())),
                ("why", Json::text(left.why)),
            ])
        });
        let pack = Json::Object(vec![
            ("folder", Json::text(pack.root.display())),
            ("files", Json::Number(pack.files.len() as u64)),
            ("bytes", Json::Number(pack.size())),
            ("uncommitted", pack.uncommitted.map_or(Json::Nothing, |n| Json::Number(n as u64))),
            ("stays", Json::List(left.collect())),
        ]);
        return print(format!("{pack}\n"));
    }
    let files = if pack.files.len() == 1 { "file" } else { "files" };
    let mut text =
        format!("{} in {} {files} would travel", size(pack.size()), count(pack.files.len()));
    // It looked at all of the repository to which the folder belongs.
    if folder.canonicalize().is_ok_and(|folder| folder != pack.root) {
        let _ = write!(text, " from {}", shown(&pack.root));
    }
    match pack.uncommitted {
        None | Some(0) => {}
        Some(1) => text.push_str(", one of them with changes that are not committed"),
        Some(n) => {
            let _ = write!(text, ", {} of them with changes that are not committed", count(n));
        }
    }
    text.push('\n');
    let left: Vec<_> = pack.left.iter().map(|left| (shown(&left.path), left.why)).collect();
    let width = left.iter().map(|(path, _)| path.chars().count()).max().unwrap_or(0).min(40);
    for (path, why) in left {
        let _ = writeln!(text, "stays at home  {path:width$}  {why}");
    }
    // From here on it is worth a thought what of it is needed.
    if pack.size() > 500_000_000 {
        text.push_str("the largest are\n");
        for (path, bytes) in pack.largest().into_iter().take(5) {
            let _ = writeln!(text, "  {:>7}  {}", size(bytes), shown(&path));
        }
    }
    print(text)
}

fn show_reach(options: &Options) -> Result<bool, String> {
    if options.list {
        let list = reach::CLOSED.iter().fold(String::new(), |mut list, block| {
            let _ = writeln!(list, "{block}");
            list
        });
        return print(list);
    }
    if options.names.is_empty() {
        return Err("reach what? For example: guest reach 192.168.1.1".to_owned());
    }
    let mut found: Vec<(&str, IpAddr)> = Vec::new();
    for name in &options.names {
        if let Ok(address) = name.parse() {
            found.push((name, address));
            continue;
        }
        let addresses =
            (name.as_str(), 0).to_socket_addrs().map_err(|error| format!("{name}: {error}"))?;
        let tried = reach::tried(addresses.map(|address| address.ip()));
        found.extend(tried.into_iter().map(|address| (name.as_str(), address)));
    }
    let label = |name: &str, address: IpAddr| {
        if name.parse::<IpAddr>().is_ok() {
            address.to_string()
        } else {
            format!("{name} ({address})")
        }
    };
    let width = found.iter().map(|(name, address)| label(name, *address).len()).max().unwrap_or(0);
    let mut text = String::new();
    for (name, address) in &found {
        let answered = reach::answer(*address);
        let (block, why) = match answered {
            Answer::Open => (None, "open to every guest that has a network"),
            Answer::Closed(block) => (Some(block), block.what),
            Answer::NoIpv6 => (None, "guests have no IPv6"),
        };
        let open = answered == Answer::Open;
        if options.json {
            let line = Json::Object(vec![
                ("name", Json::text(name)),
                ("address", Json::text(address)),
                ("open", Json::Flag(open)),
                ("block", block.map_or(Json::Nothing, Json::text)),
                ("why", Json::text(why)),
            ]);
            let _ = writeln!(text, "{line}");
        } else {
            let verdict = answer(open, if open { "open  " } else { "closed" });
            let block = block.map(|block| format!("{block}: ")).unwrap_or_default();
            let _ = writeln!(text, "{verdict}  {:width$}  {block}{why}", label(name, *address));
        }
    }
    print(text)?;
    Ok(found.iter().all(|(_, address)| reach::answer(*address) == Answer::Open))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn sizes_are_short() {
        for (bytes, text) in [
            (0, "0 bytes"),
            (999, "999 bytes"),
            (4_100, "4.1 kB"),
            (310_400_000, "310 MB"),
            (8_050_000_000, "8.0 GB"),
            (999_999_999_999, "999 GB"),
            (12_000_000_000_000_000, "12000 TB"),
        ] {
            assert_eq!(size(bytes), text);
        }
    }

    #[test]
    fn long_numbers_are_readable() {
        assert_eq!([0, 999, 1_000, 1_234_567].map(count), ["0", "999", "1,000", "1,234,567"]);
    }

    #[test]
    fn options_can_be_anywhere() {
        let args = ["a", "--json", "b"].map(str::to_owned).to_vec();
        let expected =
            Options { json: true, names: vec!["a".into(), "b".into()], ..Options::default() };
        assert_eq!(options(args), Ok(expected));
        assert!(options(vec!["--jsn".to_owned()]).is_err());
    }
}
