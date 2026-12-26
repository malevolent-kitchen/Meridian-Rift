# Compress DMI files

The optimizer makes DMI files smaller without changing the pixels or animations.

The optimizer and the icon cutter skip files that must match a saved copy byte for byte.
This applies even when you name a file on the command line.

- The game checks map previews at startup. Both tools skip DMI files in `icons/map_icons/`, plus `map_previews.dmi`, `map_previews_template.dmi`, and `greyscale_previews.dmi`.
- The `bulge_manifest` test checks the hash of each reviewed sheet in `modular_aphelion/modules/bulge/icons/templates/`. Both tools skip DMI files in that directory.

Run these commands from the root of the Git repository with Node.js 22.2 or later.
You do not need to run `npm install`.

## Preview and save changes

`--changed` compares DMI files on disk with the latest Git commit (`HEAD`).
It includes new DMI files that Git does not ignore.
Preview the savings in bytes per file.

```sh
node tools/dmi/optimize.cjs --changed
```

Review the list. Close your icon editor. A later save can undo the compression.
To scan again and save the smaller files, add `--write`.

```sh
node tools/dmi/optimize.cjs --changed --write
```

`--write` changes only the files on disk. Git keeps any copies that you already staged.

## Choose other files

To select files or directories, replace `--changed` with their paths.
This command previews both modular directories and all their subdirectories.

```sh
node tools/dmi/optimize.cjs modular_aphelion modular_nova
```

To search the entire repository, use `--all`.
Directory searches and `--all` skip new files that Git ignores.
To include an ignored file, give its path.

For a directory or `--all`, the optimizer skips files that save less than 256 bytes each.
For `--changed` or an explicit file path, it keeps any savings.

## Build with the icon cutter

The `icon-cutter` build step compresses new and changed DMI files.
It uses Bun and the same 256-byte cutoff as `--all`.
It leaves identical files alone.
It also keeps a smaller saved file if its pixels and metadata still match the new output.

## If a file fails

The optimizer reports each error and includes failed files in the total.
It keeps successful changes and returns a nonzero exit code.

To avoid overwriting a concurrent save, the optimizer uses a hard link (another name for the same file).
If the file system cannot create hard links, the optimizer leaves the original file in place.
If another program saves during replacement, the optimizer can keep both copies.
If the error names a `.bak` file, compare it with the icon before you continue.

## How compression works

A DMI file stores the icon and its animation data in a PNG file.
PNG filters prepare each row of pixels for compression.
The optimizer tries the original filters and no filters. It compares both results with the original file.

The optimizer checks the PNG structure and the DMI description.
It skips unsupported formats, such as interlaced PNGs.
If it removes the filters, it reapplies them to make sure that the original bytes match.
This includes the colors of transparent pixels.

The optimizer copies every byte outside the PNG image data blocks (`IDAT`).
This preserves palettes, animation data, and any personal information in comments.

To run the tests, use `node tools/dmi/optimize.test.cjs`.
