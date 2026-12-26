# Optimize Ogg Vorbis sounds

This tool uses [OptiVorbis](https://github.com/OptiVorbis/OptiVorbis) to compress existing Vorbis sounds without a lossy re-encode. It copies the original identification and comment packets byte for byte, including the vendor, tags, duplicate fields and padding.

## Preview and save

Install Git and Rust 1.89 or newer with Cargo. Run these commands from the repository root. The first run builds the tool.

```sh
cargo run --locked --release --manifest-path tools/ogg/Cargo.toml -- --changed
```

Review the savings. Close your audio editor and add `--write` to save smaller files.

```sh
cargo run --locked --release --manifest-path tools/ogg/Cargo.toml -- --changed --write
```

The optimizer reads the working files on disk and leaves the Git index alone. Stage the changes you want to keep after reviewing the diff.

## Choose the files

Replace `--changed` with another selection to change the scope.

| Selection | Files |
| --- | --- |
| `--changed` | Staged and unstaged changes compared with `HEAD`, plus new files Git includes |
| `--all` | All tracked and non-ignored new `.ogg` files in the worktree |
| `sound/items modular_nova` | All such files under the named directories |
| `sound/items/click.ogg` | A specific file, even if ignored |

You can mix files and directories. The tool processes each path once. Scans run in parallel. Set `RAYON_NUM_THREADS` to limit the number of workers.

## Read the results

- **Would update** shows how many files could shrink. **Updated** counts successful writes.
- **Skipped** means the file uses another format or the optimized packets would change page timing. The original stays in place. The tool also leaves equal or larger results alone.
- **Errors** include invalid checksums, incomplete data, multiple streams and failed writes. The command returns a nonzero exit code and keeps successful changes to other files.

Each replacement needs hard links on the same filesystem. If another program edits the sound during replacement, check any reported `.bak` file before continuing.

Run the tests with `cargo test --locked --manifest-path tools/ogg/Cargo.toml`.
