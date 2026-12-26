//! Every example in the documentation is what the command really prints.

use std::fs;
use std::path::{Path, PathBuf};

use super::{Folder, key};

/// The folder in which the examples are run: a project with 212 files, three of them changed.
fn project() -> Folder {
    let folder = Folder::new();
    folder.git(&["init", "--quiet"]).write(".gitignore", "/target\n");
    for i in 0..208 {
        folder.write(&format!("src/part{i}.rs"), "// 24 bytes, all the same");
    }
    folder
        .write("tests/numbers.csv", &"1,2,3,4\n".repeat(512_000))
        .write(".env", "PASSWORD=1\n")
        .write("deploy/server.key", &key())
        .commit()
        .write("src/part1.rs", "// changed")
        .write("src/part2.rs", "// changed")
        .write("notes.md", "What is not committed travels as well.\n")
        .write("target/debug/project", "");
    folder.ssh();
    fs::write(folder.0.join(".git/info/exclude"), "/bin\n").expect("a file");
    folder
}

/// All pages, wherever they are.
fn pages(at: &Path, found: &mut Vec<PathBuf>) {
    for entry in fs::read_dir(at).expect("a folder") {
        let entry = entry.expect("an entry");
        let name = entry.file_name().to_string_lossy().into_owned();
        if entry.path().is_dir() {
            if !name.starts_with('.') && name != "target" && name != "result" {
                pages(&entry.path(), found);
            }
        } else if name.ends_with(".md") {
            found.push(entry.path());
        }
    }
}

/// The commands in a page and what they are said to print. An example is a block of the kind
/// `console` in which a line with a command begins with `$ guest`.
fn examples(page: &str) -> Vec<(String, String)> {
    let mut examples = Vec::new();
    for block in page.split("\n```console\n").skip(1) {
        let block = block.split("```").next().expect("there is always a first part");
        for example in format!("\n{block}").split("\n$ ").skip(1) {
            let (command, output) = example.split_once('\n').unwrap_or((example, ""));
            if command.starts_with("guest ") {
                let output = if output.is_empty() || output.ends_with('\n') {
                    output.to_owned()
                } else {
                    format!("{output}\n")
                };
                examples.push((command.to_owned(), output));
            }
        }
    }
    examples
}

#[test]
fn every_example_is_true() {
    let root = Path::new(env!("CARGO_MANIFEST_DIR")).join("../..");
    let mut found = Vec::new();
    pages(&root, &mut found);
    let project = project();
    let mut count = 0;
    for page in found {
        for (command, expected) in examples(&fs::read_to_string(&page).expect("a page")) {
            let (_, output, said) = project.run("sh", &["-c", &command]);
            assert_eq!(output + &said, expected, "{}: {command}", page.display());
            count += 1;
        }
    }
    assert!(count > 0, "there are examples");
}
