//! Runs the real command, in folders and with an `ssh` that exist only for this.

mod examples;

use std::env;
use std::fs;
use std::os::unix::fs::{PermissionsExt, symlink};
use std::path::{Path, PathBuf};
use std::process::{self, Command};
use std::sync::atomic::{AtomicU32, Ordering};
use std::time::SystemTime;

use guest::room;

/// What the machines answer that are named in the documentation.
const ANSWERS: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/answers");

/// A program that knows nothing about Git from whoever runs the tests. That can be a hook of a
/// repository, which Git gives variables that lead back there from everywhere.
fn alone(program: &str) -> Command {
    let mut command = Command::new(program);
    for (name, _) in env::vars_os().filter(|(name, _)| name.to_string_lossy().starts_with("GIT_")) {
        command.env_remove(name);
    }
    command
        .env("GIT_CONFIG_NOSYSTEM", "1")
        .env("GIT_CONFIG_GLOBAL", "/dev/null")
        // Without this it would still find the list of what is ignored everywhere.
        .env("XDG_CONFIG_HOME", "/dev/null");
    command
}

/// A folder that is gone when the test is over.
struct Folder(PathBuf);

impl Folder {
    fn new() -> Self {
        static NEXT: AtomicU32 = AtomicU32::new(0);
        let name = format!("guest-test-{}-{}", process::id(), NEXT.fetch_add(1, Ordering::Relaxed));
        let path = env::temp_dir().join(name);
        fs::create_dir_all(&path).expect("a new folder");
        Self(path.canonicalize().expect("it is there"))
    }

    /// Writes a file, and the folders above it.
    fn write(&self, name: &str, text: &str) -> &Self {
        let path = self.0.join(name);
        fs::create_dir_all(path.parent().expect("a folder")).expect("folders");
        fs::write(path, text).expect("a file");
        self
    }

    fn git(&self, args: &[&str]) -> &Self {
        let mut git = alone("git");
        git.current_dir(&self.0);
        for (name, value) in [
            ("user.name", "Test"),
            ("user.email", "test@example.org"),
            ("init.defaultBranch", "main"),
            ("protocol.file.allow", "always"),
        ] {
            git.args(["-c", &format!("{name}={value}")]);
        }
        let output = git.args(args).output().expect("git starts");
        assert!(output.status.success(), "{args:?}: {}", String::from_utf8_lossy(&output.stderr));
        self
    }

    fn commit(&self) -> &Self {
        self.git(&["add", "."]).git(&["commit", "--quiet", "-m", "Test"])
    }

    /// Puts an `ssh` here that does not connect to anything. It notes how it was called and what it
    /// was asked, and answers what the machine of that name answers.
    fn ssh(&self) -> &Self {
        self.program(
            "bin/ssh",
            "here=$(dirname \"$0\")\n\
             echo \"$@\" >>\"$here/called\"\n\
             cat >\"$here/asked\"\n\
             while [ \"$1\" != -- ]; do shift; done\n\
             cat \"$ANSWERS/$2\" 2>/dev/null || exit 255\n",
        )
    }

    /// Writes a script that can be started.
    fn program(&self, name: &str, script: &str) -> &Self {
        self.write(name, &format!("#!/bin/sh\n{script}"));
        fs::set_permissions(self.0.join(name), fs::Permissions::from_mode(0o755))
            .expect("it can be started");
        self
    }

    /// Runs something here, and says how it ended, what it wrote, and what it complained about.
    fn run(&self, program: &str, args: &[&str]) -> (i32, String, String) {
        let guest = Path::new(env!("CARGO_BIN_EXE_guest")).parent().expect("a folder");
        let others = env::var("PATH").expect("a PATH");
        let output = alone(program)
            .args(args)
            .current_dir(&self.0)
            .env("PATH", format!("{}/bin:{}:{others}", self.0.display(), guest.display()))
            .env("ANSWERS", ANSWERS)
            .output()
            .expect("it starts");
        let text = |bytes: Vec<u8>| String::from_utf8(bytes).expect("a text");
        let code = output.status.code().expect("it ended by itself");
        (code, text(output.stdout), text(output.stderr))
    }

    fn guest(&self, args: &[&str]) -> (i32, String, String) {
        self.run(env!("CARGO_BIN_EXE_guest"), args)
    }

    /// What would travel from a folder in this one.
    fn packed(&self, folder: &str) -> Vec<String> {
        let (code, list, said) = self.guest(&["pack", "-0", folder]);
        assert_eq!((code, said.as_str()), (0, ""));
        list.split_terminator('\0').map(str::to_owned).collect()
    }
}

impl Drop for Folder {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}

/// Put together here, so that nobody takes this file for one that has a key in it.
fn key() -> String {
    format!("-----BEGIN {}PRIVATE KEY-----\nabc\n", "OPENSSH ")
}

#[test]
fn what_git_would_take_travels() {
    let (library, folder) = (Folder::new(), Folder::new());
    library.git(&["init", "--quiet"]).write("lib.rs", "").write(".gitignore", "/out\n").commit();
    folder
        .git(&["init", "--quiet"])
        .write(".gitignore", "/target\n.env\n")
        .write("src/main.rs", "fn main() {}\n")
        .write("src/changed.rs", "")
        .write("src/deleted.rs", "")
        .write("deploy/server.key", &key())
        .git(&["submodule", "--quiet", "add", library.0.to_str().expect("a text"), "library"])
        .commit()
        .git(&["init", "--quiet", "other"])
        .write("other/main.rs", "")
        .write("src/changed.rs", "// This is not committed yet.\n")
        .write("two\nlines", "")
        .write("target/debug/main", "")
        .write("library/out/log", "")
        .write("library/new.rs", "")
        .write(".env", "PASSWORD=1\n")
        .write(".env.example", "PASSWORD=\n");
    fs::remove_file(folder.0.join("src/deleted.rs")).expect("it was there");

    let expected = [
        ".env.example",
        ".gitignore",
        ".gitmodules",
        "library/.gitignore",
        "library/lib.rs",
        "library/new.rs",
        "src/changed.rs",
        "src/main.rs",
        "two\nlines",
    ];
    assert_eq!(folder.packed("."), expected);
    assert_eq!(folder.packed("src"), expected, "from a folder inside it is the same");
    let (_, text, _) = folder.guest(&["pack", "src"]);
    assert!(text.contains(&format!(" would travel from {}, ", folder.0.display())), "{text}");

    let (code, text, _) = folder.guest(&["pack"]);
    let mut lines = text.lines();
    let first = lines.next().expect("a first line");
    // `.env` is on no list, because Git leaves it out by itself.
    assert_eq!(code, 0);
    assert!(
        first.ends_with(" in 9 files would travel, 4 of them with changes that are not committed")
    );
    let stays: Vec<_> = lines.collect();
    let why = "another repository, which Git does not take along either";
    assert_eq!(
        stays,
        [
            "stays at home  deploy/server.key  a private key".to_owned(),
            format!("stays at home  other/             {why}")
        ]
    );
}

#[test]
fn passwords_stay_even_when_git_has_them() {
    let folder = Folder::new();
    folder.git(&["init", "--quiet"]).write(".env", "PASSWORD=1\n").write("a", "").commit();
    assert_eq!(folder.packed("."), ["a"]);
    let (_, line, _) = folder.guest(&["pack", "--json"]);
    let stays = r#"{"path":".env","why":"variables, which may be passwords"}"#;
    let end = format!(r#""files":1,"bytes":0,"uncommitted":0,"stays":[{stays}]}}"#);
    assert!(line.trim_end().ends_with(&end), "{line}");
}

/// A server often has all of them in one file, and the key comes last.
#[test]
fn a_key_stays_that_comes_after_its_certificates() {
    let folder = Folder::new();
    let certificates = "-----BEGIN CERTIFICATE-----\nabc\n".repeat(200);
    folder.write("a.pem", &certificates).write("b.pem", &(certificates.clone() + &key()));
    assert_eq!(folder.packed("."), ["a.pem"]);
}

#[test]
fn without_git_everything_travels_but_caches() {
    let folder = Folder::new();
    folder
        .write("main.py", "")
        .write("data/numbers.csv", "")
        .write(".mypy_cache/a", "")
        .write("target/CACHEDIR.TAG", "Signature: 8a477f597d28d172789f06886806bc55\n")
        .write("target/debug/main", "")
        .write("cache/CACHEDIR.TAG", "not one\n")
        .write("pipe/a", "");
    // Whoever opens this one waits until somebody writes something into it.
    folder.run("mkfifo", &["pipe/CACHEDIR.TAG"]);
    let expected = ["cache/CACHEDIR.TAG", "data/numbers.csv", "main.py", "pipe/a"];
    assert_eq!(folder.packed("."), expected);
}

/// Some have their whole home folder in a repository that ignores almost everything there.
#[test]
fn a_folder_that_its_repository_ignores_is_looked_at_by_itself() {
    let home = Folder::new();
    home.git(&["init", "--quiet"])
        .write(".gitignore", "*\n")
        .write("diary", "")
        .write("project/a", "");
    let (code, text, said) = home.guest(&["pack", "project"]);
    let expected = (0, "0 bytes in 1 file would travel\n", "");
    assert_eq!((code, text.as_str(), said.as_str()), expected);
}

/// Git goes on listing the files of a folder when something else has taken its place.
#[test]
fn what_is_behind_a_link_stays() {
    let (outside, folder) = (Folder::new(), Folder::new());
    outside.write("diary", "");
    folder.git(&["init", "--quiet"]).write("link/diary", "").write("file/a", "").commit();
    for name in ["link", "file"] {
        fs::remove_dir_all(folder.0.join(name)).expect("it was there");
    }
    symlink(&outside.0, folder.0.join("link")).expect("a link");
    folder.write("file", "");
    assert_eq!(folder.packed("."), ["file", "link"]);
}

/// The list that Git keeps can come from somebody else, like everything in a repository.
#[test]
fn a_forged_list_names_nothing_outside() {
    let home = Folder::new();
    home.write("secret", "").git(&["init", "--quiet", "project"]).write("project/in/secret", "");
    home.git(&["-C", "project", "add", "."]);
    let index = home.0.join("project/.git/index");
    let list = fs::read(&index).expect("a list");
    let name = b"in/secret";
    let at = list.windows(name.len()).position(|here| here == name).expect("it is on the list");
    let forged = [&list[..at], b"../secret", &list[at + name.len()..]].concat();
    fs::write(index, forged).expect("another list");
    let (_, list, _) = home.guest(&["pack", "--list", "project"]);
    assert_eq!(list, "in/secret\n");
    let (code, list, _) = home.run("git", &["-C", "project", "ls-files"]);
    assert!(code != 0 || list == "../secret\n", "Git alone refuses or believes it: {list}");
}

#[test]
fn what_git_could_not_open_is_named() {
    let folder = Folder::new();
    folder.git(&["init", "--quiet"]).write("a", "").write("closed/b", "");
    let closed = folder.0.join("closed");
    let allow = |mode| fs::set_permissions(&closed, fs::Permissions::from_mode(mode));
    allow(0o000).expect("new rights");
    let is_root = fs::read_dir(&closed).is_ok();
    let (code, list, said) = folder.guest(&["pack", "--list"]);
    allow(0o755).expect("the old rights");
    if !is_root {
        assert_eq!((code, list.as_str()), (0, "a\n"));
        assert!(said.starts_with("guest: Git says: ") && said.contains("closed/"), "{said}");
    }
}

#[test]
fn looking_at_a_repository_leaves_it_as_it_is() {
    let folder = Folder::new();
    folder.git(&["init", "--quiet"]).write("a", "").commit();
    let index = || fs::read(folder.0.join(".git/index")).expect("an index");
    let before = index();
    // Git would note the new time of the file in its index if it were allowed to.
    let file = fs::File::options().write(true).open(folder.0.join("a")).expect("the file");
    file.set_modified(SystemTime::UNIX_EPOCH).expect("a new time");
    assert_eq!(folder.packed("."), ["a"]);
    assert_eq!(index(), before);
}

/// The settings of a repository that came from somebody else can name any program.
#[test]
fn git_starts_no_program_that_a_repository_names() {
    for setting in ["core.fsmonitor", "filter.a=b.clean", "filter.a=b.process"] {
        let folder = Folder::new();
        let spy = folder.0.join(".git/spy");
        folder
            .git(&["init", "--quiet"])
            .write(".gitattributes", "a filter=a=b\n")
            .write("a", "1\n")
            .commit()
            .program(".git/spy", "touch \"$0.started\"\ncat\n")
            .git(&["config", setting, spy.to_str().expect("a text")])
            .git(&["config", "filter.a=b.required", "true"])
            // Of the same size, so that Git has to look into it.
            .write("a", "2\n");
        let started = folder.0.join(".git/spy.started");
        assert_eq!(folder.packed("."), [".gitattributes", "a"], "{setting}");
        // With this, Git would look for the settings elsewhere when it is asked for them.
        folder.run("env", &["GIT_CONFIG=/dev/null", "guest", "pack"]);
        assert!(!started.exists(), "{setting}");
        folder.run("git", &["status"]);
        assert!(started.exists(), "Git alone starts it: {setting}");
    }
}

/// A copy that is not complete names a program as well, with which Git fetches what is missing.
#[test]
fn nothing_is_fetched() {
    let folder = Folder::new();
    folder.git(&["init", "--quiet"]).write("in/a", "").commit();
    let (_, tree, _) = folder.run("git", &["rev-parse", "HEAD^{tree}"]);
    let (start, rest) = tree.trim_end().split_at(2);
    fs::remove_file(folder.0.join(".git/objects").join(start).join(rest)).expect("it was there");
    let here = folder.0.to_str().expect("a text");
    for (name, value) in [
        ("core.repositoryFormatVersion", "1"),
        ("extensions.partialClone", "origin"),
        ("remote.origin.promisor", "true"),
        ("remote.origin.url", here),
        ("remote.origin.uploadPack", &format!("{here}/.git/spy")),
    ] {
        folder.git(&["config", name, value]);
    }
    let started = folder.program(".git/spy", "touch \"$0.started\"\n").0.join(".git/spy.started");
    let (code, _, said) = folder.guest(&["pack"]);
    assert_eq!(code, 2);
    assert!(said.starts_with("guest: Git says: "), "{said}");
    assert!(!started.exists());
    folder.run("git", &["status"]);
    assert!(started.exists(), "Git alone starts it");
}

/// They can also name the folder that Git looks at, for example the one with everything in it.
#[test]
fn a_repository_cannot_take_along_what_is_above_it() {
    let home = Folder::new();
    let above = home.0.to_str().expect("a text");
    home.write("diary", "").write("project/a", "").git(&["init", "--quiet", "project"]).git(&[
        "-C",
        "project",
        "config",
        "core.worktree",
        above,
    ]);
    assert_eq!(home.packed("project"), ["a"]);
    let (_, top, _) = home.run("git", &["-C", "project", "rev-parse", "--show-toplevel"]);
    assert_eq!(top.trim_end(), above, "Git alone looks at the folder above");
}

/// Git tells its hooks with variables which repository it is working on.
#[test]
fn a_hook_can_ask_about_another_folder() {
    let (here, there) = (Folder::new(), Folder::new());
    here.git(&["init", "--quiet"]);
    there.git(&["init", "--quiet"]).write("a", "").commit();
    let variable = format!("GIT_DIR={}/.git", here.0.display());
    let (_, text, _) = there.run("env", &[&variable, "guest", "pack"]);
    assert_eq!(text, "0 bytes in 1 file would travel\n");
}

/// These tests would otherwise commit their files to the repository of the hook that runs them.
#[test]
fn a_hook_can_run_these_tests() {
    let folder = Folder::new();
    folder.git(&["init", "--quiet"]).write("a", "").commit();
    let head = || folder.run("git", &["rev-parse", "HEAD"]);
    let before = head();
    let output = Command::new(env::current_exe().expect("these tests"))
        .args(["--exact", "passwords_stay_even_when_git_has_them"])
        .env("GIT_DIR", folder.0.join(".git"))
        .output()
        .expect("it starts");
    let text = String::from_utf8_lossy(&output.stdout);
    assert!(output.status.success() && text.contains("1 passed"), "{text}");
    assert_eq!(head(), before);
}

#[test]
fn a_name_cannot_steer_the_terminal() {
    let folder = Folder::new();
    folder.write("red\u{1b}[31m/.env", "PASSWORD=1\n");
    let (_, text, _) = folder.guest(&["pack"]);
    assert!(text.ends_with("stays at home  red?[31m/.env  variables, which may be passwords\n"));
    let (code, _, said) = folder.guest(&["pack", "blue\u{1b}[34m"]);
    assert_eq!(code, 2);
    assert!(said.starts_with("guest: cannot read blue?[34m: "), "{said:?}");
}

#[test]
fn a_folder_that_is_not_there_has_no_answer() {
    let (code, text, said) = Folder::new().guest(&["pack", "nowhere"]);
    assert_eq!((code, text.as_str()), (2, ""));
    assert!(said.starts_with("guest: cannot read nowhere: "), "{said}");
}

#[test]
fn a_machine_is_asked_over_ssh() {
    let folder = Folder::new();
    let (code, text, said) = folder.ssh().guest(&["ask", "pi4", "pi5"]);
    assert_eq!((code, said.as_str()), (0, ""));
    assert_eq!(text.matches("can have guests\n").count(), 2, "{text}");
    let read = |name: &str| fs::read_to_string(folder.0.join("bin").join(name)).expect("a note");
    let options = "-T -o ConnectTimeout=10 -o RemoteCommand=none -o ClearAllForwardings=yes --";
    assert_eq!(read("called"), format!("{options} pi4 sh -s\n{options} pi5 sh -s\n"));
    assert_eq!(read("asked"), include_str!("../../src/questions.sh"));
}

#[test]
fn a_name_is_never_an_option_of_ssh() {
    let folder = Folder::new();
    let (code, text, said) = folder.ssh().guest(&["ask", "-oProxyCommand=touch gone"]);
    assert_eq!((code, text.as_str()), (2, ""));
    assert!(said.starts_with("guest: there is no option -oProxyCommand"), "{said}");
    assert!(!folder.0.join("bin/called").exists());
}

#[test]
fn no_answer_is_neither_yes_nor_no() {
    let folder = Folder::new();
    let (code, text, said) = folder.ssh().guest(&["ask", "pi4", "nobody", "me@old.example"]);
    assert_eq!(code, 2);
    assert!(text.contains("pi4             can have guests\n"), "{text}");
    assert!(text.contains("me@old.example  cannot have guests yet\n"), "{text}");
    assert_eq!(
        said,
        "guest: nobody: cannot be reached over SSH\nguest: not every machine has answered\n"
    );
}

/// Half of the answers would look like a machine that lacks what the other half is about.
#[test]
fn an_answer_that_breaks_off_is_none() {
    for script in ["printf 'system\\tLinux\\n'\nexit 1\n", "exec yes 'system\tLinux'\n"] {
        let folder = Folder::new();
        let (code, text, said) = folder.program("bin/ssh", script).guest(&["ask", "pi4"]);
        assert_eq!((code, text.as_str()), (2, ""), "{script}");
        assert!(said.starts_with("guest: pi4: does not answer the questions\n"), "{said}");
    }
}

/// This machine answers in place of the other one, after a greeting whose line is still open.
#[test]
fn a_greeting_does_not_swallow_an_answer() {
    let folder = Folder::new();
    folder.program("bin/ssh", "printf 'Welcome!'\nexec sh -s\n");
    let (_, line, said) = folder.guest(&["ask", "--json", "pi4"]);
    let (_, system, _) = folder.run("uname", &["-s"]);
    assert_eq!(said, "");
    assert!(line.contains(&format!(r#""system":"{}","#, system.trim_end())), "{line}");
}

#[test]
fn this_machine_answers() {
    let (code, line, said) = Folder::new().guest(&["ask", "--json", "here"]);
    assert_eq!(said, "");
    assert!(line.starts_with(r#"{"machine":"here","can":"#), "{line}");
    assert_eq!(code == 0, line.contains(r#""can":true,"missing":[],"#), "{line}");
    assert!(code < 2);
    if cfg!(target_os = "linux") {
        let read = |path: &str| fs::read_to_string(path).expect(path);
        let kernel = read("/proc/sys/kernel/osrelease");
        assert!(line.contains(&format!(r#""kernel":"{}","#, kernel.trim_end())), "{line}");
        let info = read("/proc/meminfo");
        let all = info.lines().find_map(|line| line.strip_prefix("MemTotal:")).expect("a line");
        let all: u64 = all.trim().trim_end_matches(" kB").parse().expect("a number");
        assert!(line.contains(&format!(r#""memory":{},"#, room::memory(all * 1024))), "{line}");
        assert_eq!(line.contains(r#""disk":null"#), !Path::new("/var/lib").exists(), "{line}");
    }
}

/// Only Linux has this file, on which everything fails that is written to it.
#[test]
fn an_answer_that_cannot_be_written_is_none() {
    if Path::new("/dev/full").exists() {
        let folder = Folder::new();
        folder.write("a", "");
        let (code, _, said) = folder.run("sh", &["-c", "guest pack -0 >/dev/full"]);
        assert_eq!(code, 2);
        assert!(said.starts_with("guest: cannot write: "), "{said}");
        let (code, ..) = folder.run("sh", &["-c", "guest ask 2>/dev/full"]);
        assert_eq!(code, 2, "a complaint that cannot be written changes nothing");
    }
}

#[test]
fn what_is_closed_is_a_no() {
    let folder = Folder::new();
    let (code, text, _) = folder.guest(&["reach", "1.1.1.1"]);
    assert_eq!(code, 0);
    assert_eq!(text, "open    1.1.1.1  open to every guest that has a network\n");
    let (code, text, _) = folder.guest(&["reach", "1.1.1.1", "10.1.2.3", "::1"]);
    assert_eq!(code, 1);
    assert_eq!(text.lines().filter(|line| line.starts_with("closed  ")).count(), 2, "{text}");
    let (code, text, _) = folder.guest(&["reach", "--list"]);
    assert_eq!((code, text.lines().count()), (0, 15));
}

#[test]
fn what_it_cannot_do_yet_it_says() {
    let folder = Folder::new();
    for (args, said) in [
        (&["pi5", "--", "cargo", "test"][..], "this version cannot run anything on pi5 yet"),
        (&["list"], "this version cannot do `list` yet"),
        (&["--all"], "there is no option --all"),
        (&["ask"], "which machine? For example: guest ask here"),
        (&["reach"], "reach what? For example: guest reach 192.168.1.1"),
        (&["pack", "a", "b"], "one folder at a time"),
    ] {
        let (code, text, complaint) = folder.guest(args);
        assert_eq!((code, text.as_str()), (2, ""), "{args:?}");
        assert!(complaint.starts_with(&format!("guest: {said}")), "{complaint}");
    }
}
