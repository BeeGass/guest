//! What travels to the other machine, and what stays at home.
//!
//! Everything that Git would take travels, also what is not committed yet. Files that usually hold
//! passwords or private keys stay, even when Git has them, and are named.

use std::collections::{BTreeMap, BTreeSet};
use std::env;
use std::ffi::{OsStr, OsString};
use std::fmt;
use std::fs::{self, File};
use std::io::{self, Read};
use std::os::unix::ffi::{OsStrExt, OsStringExt};
use std::path::{Component, Path, PathBuf};
use std::process::{Command, Output};

/// A file with a private key in it is small. Larger ones are not read.
const LARGEST_KEY: u64 = 64 * 1024;

/// A file that travels.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Packed {
    /// Where it is, seen from the folder.
    pub path: PathBuf,
    /// Its size in bytes.
    pub size: u64,
}

/// Something that stays at home.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Left {
    /// Where it is, seen from the folder.
    pub path: PathBuf,
    /// Why it stays.
    pub why: Why,
}

/// Why something stays at home.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Why {
    /// A file with variables, such as `.env`.
    Variables,
    /// A file with passwords for other services, such as `.netrc`.
    Login,
    /// A private key.
    Key,
    /// Another repository that this one does not know.
    Repository,
    /// A folder that a tool fills again by itself.
    Cache,
}

impl fmt::Display for Why {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(match self {
            Self::Variables => "variables, which may be passwords",
            Self::Login => "passwords for other services",
            Self::Key => "a private key",
            Self::Repository => "another repository, which Git does not take along either",
            Self::Cache => "a cache",
        })
    }
}

/// Why a folder could not be looked at.
#[derive(Debug)]
pub enum Error {
    /// Git refused, and this is what it said.
    Git(String),
    /// A file or folder could not be read.
    Read(PathBuf, io::Error),
}

impl fmt::Display for Error {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Git(said) => write!(f, "Git says: {said}"),
            Self::Read(path, error) => write!(f, "cannot read {}: {error}", path.display()),
        }
    }
}

impl std::error::Error for Error {}

/// What travels from one folder, and what does not.
#[derive(Debug, Default)]
pub struct Pack {
    /// The folder. In a repository it is the one at the top.
    pub root: PathBuf,
    /// What travels.
    pub files: Vec<Packed>,
    /// What stays at home.
    pub left: Vec<Left>,
    /// How many of the files that travel are new or changed since the last commit, if there is a
    /// repository.
    pub uncommitted: Option<usize>,
    /// What Git said besides, for example that it could not open a folder.
    pub remarks: Vec<String>,
}

impl Pack {
    /// Looks at a folder. In a repository it looks at all of it, wherever in it the folder is. A
    /// folder that its repository ignores is looked at by itself.
    ///
    /// # Errors
    ///
    /// When Git refuses to look at its repository, or a folder cannot be read.
    pub fn of(folder: &Path) -> Result<Self, Error> {
        let folder = fs::canonicalize(folder).map_err(|error| Error::Read(folder.into(), error))?;
        // Git is not asked for the top, because the settings of a repository can name any folder.
        let top = folder.ancestors().find(|above| above.join(".git").exists());
        // Some have their whole home folder in a repository that ignores almost everything there.
        let top = top.filter(|top| *top == folder || !Git::at(&folder).ignores_it());
        let mut pack = Self { root: top.unwrap_or(&folder).to_owned(), ..Self::default() };
        if top.is_some() {
            pack.add_repository(Path::new(""))?;
        } else {
            pack.add_folder(Path::new(""))?;
        }
        pack.files.sort_by(|a, b| a.path.cmp(&b.path));
        pack.left.sort_by(|a, b| a.path.cmp(&b.path));
        Ok(pack)
    }

    /// The size of everything that travels, in bytes.
    #[must_use]
    pub fn size(&self) -> u64 {
        self.files.iter().map(|file| file.size).sum()
    }

    /// The folders at the top, and the files next to them, the largest first.
    #[must_use]
    pub fn largest(&self) -> Vec<(PathBuf, u64)> {
        let mut sizes = BTreeMap::new();
        for file in &self.files {
            let top =
                file.path.components().next().map_or_else(PathBuf::new, |c| PathBuf::from(&c));
            *sizes.entry(top).or_insert(0) += file.size;
        }
        let mut sizes: Vec<_> = sizes.into_iter().collect();
        sizes.sort_by_key(|(_, size)| std::cmp::Reverse(*size));
        sizes
    }

    /// What Git would take, in submodules as well.
    fn add_repository(&mut self, at: &Path) -> Result<(), Error> {
        let folder = self.root.join(at);
        let git = Git::at(&folder).without_filters()?;
        let list =
            ["ls-files", "-z", "--cached", "--others", "--exclude-standard", "--deduplicate"];
        let status = ["status", "-z", "--porcelain=v1", "--untracked-files=all", "--no-renames"];
        let status = [&status[..], &["--ignore-submodules=all"]].concat();
        // Every line begins with two letters and a space.
        let changed = git.ask(&status)?.stdout;
        let changed: BTreeSet<&[u8]> =
            changed.split(|byte| *byte == 0).filter_map(|line| line.get(3..)).collect();
        let listed = git.ask(&list)?;
        let remarks = String::from_utf8_lossy(&listed.stderr);
        self.remarks.extend(remarks.lines().map(str::to_owned));
        // The folder of the file before, and whether it is really there.
        let mut above = (Path::new(""), true);
        for name in paths(&listed.stdout) {
            let parent = name.parent().unwrap_or(name);
            if parent != above.0 {
                above = (parent, is_within(&folder, parent));
            }
            // A link or a file has taken the place of the folder, and Git counts the file as deleted.
            // Or the name leads out of the project, which only a forged index has.
            if !above.1 || name.file_name().is_none() {
                continue;
            }
            // An unknown repository is the only folder that Git lists as one.
            if name.as_os_str().as_bytes().ends_with(b"/") {
                self.left.push(Left { path: at.join(name), why: Why::Repository });
                continue;
            }
            let new = changed.contains(name.as_os_str().as_bytes());
            let path = at.join(name);
            let full = self.root.join(&path);
            match fs::symlink_metadata(&full) {
                Ok(found) if found.is_dir() && full.join(".git").exists() => {
                    self.add_repository(&path)?;
                }
                Ok(found) if !found.is_dir() => {
                    let travels = self.add_file(path, &found);
                    *self.uncommitted.get_or_insert(0) += usize::from(travels && new);
                }
                // A submodule that was never fetched, or a file that was deleted and not committed.
                Ok(_) => {}
                Err(error) if error.kind() == io::ErrorKind::NotFound => {}
                Err(error) => return Err(Error::Read(full, error)),
            }
        }
        Ok(())
    }

    /// Everything but caches.
    fn add_folder(&mut self, at: &Path) -> Result<(), Error> {
        let full = self.root.join(at);
        let unreadable = |error| Error::Read(full.clone(), error);
        for entry in fs::read_dir(&full).map_err(unreadable)? {
            let entry = entry.map_err(unreadable)?;
            let path = at.join(entry.file_name());
            let found = entry.metadata().map_err(unreadable)?;
            if !found.is_dir() {
                if found.is_file() || found.is_symlink() {
                    self.add_file(path, &found);
                }
            } else if is_cache(&entry.path()) {
                self.left.push(Left { path, why: Why::Cache });
            } else if entry.path().join(".git").exists() {
                self.add_repository(&path)?;
            } else {
                self.add_folder(&path)?;
            }
        }
        Ok(())
    }

    /// Puts a file on one of the two lists, and says whether it travels.
    fn add_file(&mut self, path: PathBuf, found: &fs::Metadata) -> bool {
        let mut content = Vec::new();
        if found.is_file() && found.len() <= LARGEST_KEY {
            // What cannot be read cannot travel either, and the transfer will say so.
            if let Ok(file) = File::open(self.root.join(&path)) {
                let _ = file.take(LARGEST_KEY).read_to_end(&mut content);
            }
        }
        let why = secret(path.file_name().unwrap_or_default(), &content);
        match why {
            Some(why) => self.left.push(Left { path, why }),
            None => self.files.push(Packed { path, size: found.len() }),
        }
        why.is_none()
    }
}

/// Whether a file stays at home, by its name and by what is in it.
fn secret(name: &OsStr, content: &[u8]) -> Option<Why> {
    let name = name.to_string_lossy().to_lowercase();
    let name = original(&name);
    // `.env`, `.env.local`, `.env-prod` and `prod.env`, but not `.envrc` and `test.env.ts`, which
    // are code.
    let more = |rest: &str| rest.starts_with(char::is_alphanumeric);
    let variables = name.ends_with(".env") || name.strip_prefix(".env").is_some_and(|r| !more(r));
    let template = ["example", "sample", "template", "dist"];
    if variables && !name.split(|c: char| !c.is_alphanumeric()).any(|word| template.contains(&word))
    {
        return Some(Why::Variables);
    }
    if [".netrc", "_netrc", ".git-credentials", ".pgpass", ".pypirc"].contains(&name) {
        return Some(Why::Login);
    }
    let end = name.rsplit_once('.').map_or("", |(_, end)| end);
    let by_name = ["p12", "pfx", "jks", "keystore", "kdbx", "ppk"].contains(&end);
    let has_texts = ["json", "yaml", "yml", "toml"].contains(&end);
    (by_name || has_key(content, has_texts)).then_some(Why::Key)
}

/// The name of the file from which an editor or a person has made this copy: `.env` for `.env~`,
/// `#.env#`, `.env.bak` and `..env.swp`.
fn original(name: &str) -> &str {
    let name = name.trim_matches('#').trim_end_matches('~');
    let name = [".swp", ".swo", ".bak", ".backup", ".old", ".orig", ".save", ".tmp"]
        .iter()
        .find_map(|end| name.strip_suffix(end))
        .unwrap_or(name);
    name.strip_prefix('.').filter(|rest| rest.starts_with('.')).unwrap_or(name)
}

/// Whether there is a private key in a file. A text in code that only looks like one belongs to the
/// code, but in a file with settings it is one, with its line breaks written as `\n`.
fn has_key(content: &[u8], has_texts: bool) -> bool {
    // Some editors put a mark in front of everything.
    let content = content.strip_prefix(b"\xef\xbb\xbf").unwrap_or(content);
    let begins = |line: &[u8]| {
        let line = line.trim_ascii_start();
        line.starts_with(b"-----BEGIN ") && find(line, b"PRIVATE KEY").next().is_some()
    };
    // Those of age are one word, which can be anywhere.
    let is_word = |at: usize| {
        let word =
            |byte: &&u8| byte.is_ascii_uppercase() || byte.is_ascii_digit() || **byte == b'-';
        content[at..].iter().take_while(word).count() >= 65
    };
    content.split(|byte| *byte == b'\n').any(begins)
        || has_texts && find(content, b"PRIVATE KEY-----\\n").next().is_some()
        || find(content, b"AGE-SECRET-KEY-").any(is_word)
}

/// The places at which something is found.
fn find<'a>(content: &'a [u8], part: &'a [u8]) -> impl Iterator<Item = usize> + 'a {
    (0..content.len()).filter(move |at| content[*at..].starts_with(part))
}

/// Whether a path leads to a folder in this one, without a link on the way.
fn is_within(folder: &Path, path: &Path) -> bool {
    let mut full = folder.to_owned();
    path.components().all(|part| {
        full.push(part);
        matches!(part, Component::Normal(_))
            && fs::symlink_metadata(&full).is_ok_and(|found| found.is_dir())
    })
}

/// Tools mark their caches with a file for this purpose (<https://bford.info/cachedir/>). Some only
/// have a name.
fn is_cache(folder: &Path) -> bool {
    let name = folder.file_name().unwrap_or_default().to_string_lossy();
    let mark = folder.join("CACHEDIR.TAG");
    let marked = || {
        let mut start = [0; 43];
        // Anything but a file, such as a pipe, could keep us waiting for ever.
        fs::symlink_metadata(&mark).is_ok_and(|found| found.is_file())
            && File::open(&mark).is_ok_and(|mut file| file.read_exact(&mut start).is_ok())
            && start == *b"Signature: 8a477f597d28d172789f06886806bc55"
    };
    name.starts_with('.') && name.ends_with("cache") || marked()
}

/// Git, which is only asked about a folder. The settings of a repository can come from anybody, and
/// some of them name programs that Git starts when it compares files. None of these may start here,
/// and nothing may change: Git does not tidy its index, and does not fetch what a partial copy
/// lacks.
struct Git<'a> {
    folder: &'a Path,
    /// Settings that count more than those of the repository.
    settings: Vec<(OsString, &'static str)>,
}

impl<'a> Git<'a> {
    /// Without the program that watches a folder for Git.
    fn at(folder: &'a Path) -> Self {
        Self { folder, settings: vec![("core.fsmonitor".into(), "false")] }
    }

    /// Also without the programs through which Git sends the content of files. A large file that
    /// such a program looks after then counts as changed when only its time is new.
    fn without_filters(mut self) -> Result<Self, Error> {
        let output = self.run(&["config", "-z", "--name-only", "--get-regexp", r"^filter\."])?;
        // It ends with 1 when there are none. If something is wrong, the next question shows it.
        let names: BTreeSet<&[u8]> = output
            .stdout
            .split(|byte| *byte == 0)
            .filter_map(|name| name.get(..name.iter().rposition(|byte| *byte == b'.')?))
            .collect();
        for name in names {
            for (what, value) in [("clean", ""), ("process", ""), ("required", "false")] {
                let setting = [name, b".", what.as_bytes()].concat();
                self.settings.push((OsString::from_vec(setting), value));
            }
        }
        Ok(self)
    }

    /// Whether the folder belongs to a repository that ignores it.
    fn ignores_it(&self) -> bool {
        self.run(&["check-ignore", "--quiet", "."]).is_ok_and(|output| output.status.success())
    }

    fn run(&self, args: &[&str]) -> Result<Output, Error> {
        let mut git = Command::new("git");
        git.args(["--no-optional-locks", "-C"]).arg(self.folder).args(args);
        // Git before 2.45 does not know the first of these, and the second one stops it as well.
        git.env("GIT_NO_LAZY_FETCH", "1").env("GIT_ALLOW_PROTOCOL", "none");
        // Git gives these to its hooks. They would lead it to another repository, or to other
        // settings than those of this one.
        for other in [
            "GIT_DIR",
            "GIT_WORK_TREE",
            "GIT_COMMON_DIR",
            "GIT_INDEX_FILE",
            "GIT_OBJECT_DIRECTORY",
            "GIT_CONFIG",
        ] {
            git.env_remove(other);
        }
        // Settings can come in from outside in the same way, and those stay.
        let before = env::var("GIT_CONFIG_COUNT").ok().and_then(|n| n.parse().ok()).unwrap_or(0);
        git.env("GIT_CONFIG_COUNT", (before + self.settings.len()).to_string());
        for (i, (name, value)) in (before..).zip(&self.settings) {
            git.env(format!("GIT_CONFIG_KEY_{i}"), name);
            git.env(format!("GIT_CONFIG_VALUE_{i}"), value);
        }
        git.output()
            .map_err(|error| Error::Git(format!("nothing, because it cannot be started: {error}")))
    }

    /// What it answers, unless it refuses.
    fn ask(&self, args: &[&str]) -> Result<Output, Error> {
        let output = self.run(args)?;
        if output.status.success() {
            Ok(output)
        } else {
            Err(Error::Git(String::from_utf8_lossy(&output.stderr).trim().to_owned()))
        }
    }
}

/// The paths in a list in which each ends with a zero.
fn paths(list: &[u8]) -> impl Iterator<Item = &Path> {
    list.split(|byte| *byte == 0)
        .filter(|path| !path.is_empty())
        .map(|path| Path::new(OsStr::from_bytes(path)))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn why(name: &str, content: &str) -> Option<Why> {
        secret(OsStr::new(name), content.as_bytes())
    }

    #[test]
    fn variables_stay_and_templates_travel() {
        for name in [".env", ".env.local", ".env-prod", "prod.env", ".ENV"] {
            assert_eq!(why(name, "A=1"), Some(Why::Variables), "{name}");
        }
        for name in [".env.example", ".env_sample", "example.env", ".envrc", "env", "test.env.ts"] {
            assert_eq!(why(name, "A=1"), None, "{name}");
        }
    }

    #[test]
    fn files_that_are_made_for_passwords_stay() {
        for name in [".netrc", ".git-credentials", ".pgpass", ".pypirc"] {
            assert_eq!(why(name, ""), Some(Why::Login), "{name}");
        }
        assert_eq!(why("netrc.md", ""), None);
    }

    #[test]
    fn copies_stay_like_the_file_they_were_made_of() {
        for name in ["prod.env~", "prod.env.bak", "#prod.env#", ".prod.env.swp", "..env.swp"] {
            assert_eq!(why(name, "A=1"), Some(Why::Variables), "{name}");
        }
        assert_eq!(why(".netrc.old", ""), Some(Why::Login));
        assert_eq!(why("store.p12.orig", ""), Some(Why::Key));
        for name in [".env.example.bak", "main.rs~", "#", "~", ".bak"] {
            assert_eq!(why(name, "A=1"), None, "{name}");
        }
    }

    #[test]
    fn a_key_is_known_by_what_is_in_it() {
        // Put together here, so that nobody takes this file for one that has a key in it.
        for kind in ["", "RSA ", "OPENSSH ", "ENCRYPTED "] {
            let key = format!("-----BEGIN {kind}PRIVATE KEY-----\nabc\n");
            assert_eq!(why("server", &key), Some(Why::Key), "{kind}");
            assert_eq!(why("server.pem", &format!("Bag Attributes\n{key}")), Some(Why::Key));
            assert_eq!(why("server.key", &format!("\u{feff}{key}")), Some(Why::Key));
            let in_yaml = format!("key: |\n  {}", key.replace('\n', "\n  "));
            assert_eq!(why("secret.yaml", &in_yaml), Some(Why::Key));
            let in_a_text = format!("{{ \"key\": \"{}\" }}", key.replace('\n', "\\n"));
            for name in ["account.json", "secret.yml", "settings.toml"] {
                assert_eq!(why(name, &in_a_text), Some(Why::Key), "{name}");
            }
            assert_eq!(why("test.rs", &in_a_text), None, "a text in code belongs to the code");
        }
        assert_eq!(why("store.p12", "\u{1}"), Some(Why::Key));
        assert_eq!(why("server.pem", "-----BEGIN CERTIFICATE-----\nabc\n"), None);
        assert_eq!(why("p12", ""), None);
        assert_eq!(
            why("about.md", "A file with `-----BEGIN PRIVATE KEY-----` in it is a key."),
            None
        );
    }

    #[test]
    fn a_key_of_age_is_known_wherever_it_is() {
        for start in ["AGE-SECRET-KEY-1", "AGE-SECRET-KEY-PQ-1"] {
            let key = format!("{start}{}", "QPZ".repeat(20));
            assert_eq!(why("keys.txt", &format!("# created\n{key}\n")), Some(Why::Key));
            assert_eq!(why("start.sh", &format!("export SOPS_AGE_KEY={key}\n")), Some(Why::Key));
        }
        assert_eq!(why("about.md", "It begins with `AGE-SECRET-KEY-1`."), None);
    }
}
