mod vorbis;

#[cfg(test)]
mod tests;

use anyhow::{bail, ensure, Context, Result};
use rayon::prelude::*;
use std::collections::BTreeSet;
use std::env;
use std::fs;
use std::io::Write;
use std::path::{Path, PathBuf};
use std::process::Command;
use tempfile::NamedTempFile;

const USAGE: &str = "Usage: optimize-ogg [--write] (--all | --changed | FILE_OR_DIRECTORY...)";

fn git(dir: &Path, args: &[&str]) -> Result<String> {
    let output = Command::new("git").current_dir(dir).args(args).output()?;
    ensure!(
        output.status.success(),
        "Git could not list files. Run in a Git worktree."
    );
    Ok(String::from_utf8(output.stdout)?)
}

fn discover(dir: &Path, changed: bool, files: &mut BTreeSet<PathBuf>) -> Result<()> {
    let spec = ":(icase)*.ogg";
    let mut names = if changed {
        let args = [
            "diff",
            "--name-only",
            "--no-renames",
            "--diff-filter=d",
            "-z",
            "HEAD",
            "--",
            spec,
        ];
        git(dir, &args)?
    } else {
        git(dir, &["ls-files", "-z", "--", spec])?
    };
    names.push_str(&git(
        dir,
        &["ls-files", "-oz", "--exclude-standard", "--", spec],
    )?);
    for name in names.split_terminator('\0') {
        let path = dir.join(name);
        if path.try_exists()? {
            files.insert(path);
        }
    }
    Ok(())
}

fn select(targets: &[String]) -> Result<BTreeSet<PathBuf>> {
    let mut files = BTreeSet::new();
    if targets.len() == 1 && matches!(targets[0].as_str(), "--all" | "--changed") {
        let root = git(Path::new("."), &["rev-parse", "--show-toplevel"])?;
        let root = Path::new(root.trim_end_matches(['\r', '\n'])).canonicalize()?;
        discover(&root, targets[0] == "--changed", &mut files)?;
    } else {
        ensure!(
            !targets.is_empty() && !targets.iter().any(|arg| arg.starts_with('-')),
            USAGE
        );
        for target in targets {
            let path = Path::new(target);
            ensure!(!path.is_symlink(), "Refusing a symbolic link: {target}");
            let path = path
                .canonicalize()
                .with_context(|| format!("Cannot open {target}"))?;
            if path.is_dir() {
                discover(&path, false, &mut files)?;
            } else {
                files.insert(path);
            }
        }
    }
    Ok(files)
}

// Save beside the original. Neither installation nor recovery may overwrite a concurrent edit.
fn replace(path: &Path, source: &[u8], result: &[u8], permissions: fs::Permissions) -> Result<()> {
    let dir = path.parent().context("missing parent directory")?;
    let mut temp = NamedTempFile::new_in(dir)?;
    temp.write_all(result)?;
    temp.as_file().set_permissions(permissions)?;
    temp.as_file().sync_all()?;
    // Reserve the backup name and check hard-link support before moving the source.
    let backup = temp.path().with_extension("bak");
    fs::hard_link(temp.path(), &backup)?;
    if let Err(error) = fs::rename(path, &backup) {
        fs::remove_file(backup)?;
        return Err(error.into());
    }
    let unchanged = || -> Result<()> {
        ensure!(
            backup.symlink_metadata()?.is_file() && fs::read(&backup)? == source,
            "file changed during optimization"
        );
        Ok(())
    };
    let install = || -> Result<()> {
        unchanged()?;
        temp.persist_noclobber(path)?;
        unchanged()
    };
    let result = install();
    if let Err(error) = &result {
        if fs::hard_link(&backup, path).is_err() {
            bail!("{error}. Original kept at {}", backup.display());
        }
    }
    fs::remove_file(backup)?;
    result
}

struct Stats {
    size: usize,
    saved: usize,
    skipped: Option<&'static str>,
}

fn process(path: &Path, write: bool) -> Result<Stats> {
    let stat = path.symlink_metadata()?;
    ensure!(
        stat.is_file()
            && path
                .extension()
                .is_some_and(|ext| ext.eq_ignore_ascii_case("ogg")),
        "expected a regular .ogg file"
    );
    let source = fs::read(path)?;
    let size = source.len();
    let mut stats = Stats {
        size,
        saved: 0,
        skipped: None,
    };
    match vorbis::optimize(&source)? {
        vorbis::Outcome::Skipped(reason) => stats.skipped = Some(reason),
        vorbis::Outcome::Smaller(output) => {
            if write {
                ensure!(!stat.permissions().readonly(), "file is read-only");
                ensure!(
                    path.canonicalize()? == path,
                    "path passes through a symbolic link"
                );
                replace(path, &source, &output, stat.permissions())?;
            }
            stats.saved = size - output.len();
        }
        vorbis::Outcome::Unchanged => {}
    }
    Ok(stats)
}

fn main() -> Result<()> {
    let mut targets: Vec<_> = env::args().skip(1).collect();
    if targets.iter().any(|arg| arg == "--help") {
        println!("{USAGE}");
        return Ok(());
    }
    let write = targets.iter().any(|arg| arg == "--write");
    targets.retain(|arg| arg != "--write");
    let files: Vec<_> = select(&targets)?.into_iter().collect();
    let results: Vec<_> = files.par_iter().map(|path| process(path, write)).collect();
    let cwd = env::current_dir()?.canonicalize()?;
    let (mut bytes, mut saved, mut changed, mut skipped, mut errors) = (0u64, 0u64, 0, 0, 0);
    for (file, result) in files.iter().zip(results) {
        let name = file
            .strip_prefix(&cwd)
            .unwrap_or_else(|_| Path::new(file.file_name().unwrap_or_default()))
            .display();
        match result {
            Ok(stats) => {
                bytes += stats.size as u64;
                if let Some(reason) = stats.skipped {
                    skipped += 1;
                    println!("Skipped ({reason})\t{name}");
                } else if stats.saved > 0 {
                    changed += 1;
                    saved += stats.saved as u64;
                    println!("{} bytes\t{name}", stats.saved);
                }
            }
            Err(error) => {
                errors += 1;
                eprintln!("{name}: {error:#}");
            }
        }
    }
    let action = if write { "Updated" } else { "Would update" };
    let percent = 100.0 * saved as f64 / bytes.max(1) as f64;
    let count = files.len();
    println!("{action} {changed}/{count} files, saving {saved} of {bytes} bytes ({percent:.2}%). {skipped} skipped. {errors} errors.");
    ensure!(errors == 0, "some files failed");
    Ok(())
}
