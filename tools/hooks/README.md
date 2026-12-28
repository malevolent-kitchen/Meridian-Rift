# Git Integration Hooks

This folder contains installable scripts for Git [hooks] and [merge drivers].
Use of these hooks and drivers is optional and they must be installed
explicitly before they take effect.

To install the current set of hooks, or update if new hooks are added, run
`Install.bat` (Windows) or `tools/hooks/install.sh` (Unix-like) as appropriate.

If your Git GUI does not support a given hook, there is usually a `.bat` file
or other script you can run instead - see the links below for details.

## Hooks

- **Pre-commit**: Adds `@mod` tags to staged upstream edits and runs [mapmerge2] on maps.
- **DMI merger**: Attempts to [fix icon conflicts] when performing a Git merge.
- **DMM merger**: Attempts to [fix map conflicts] when performing a Git merge.

## Automatic edit tags

If you installed MapMerge through this repository, the existing pre-commit
hook picks up the tagger automatically. For a fresh clone, use the installer
above. Check for custom hooks and merge drivers first. The installer removes
ones it doesn't recognize.

Stage your changes with `git add` and run `git commit` without paths. The hook
compares staged edits to `HEAD`, preserves saved originals and explanations,
and runs MapMerge last when the commit includes maps.

| Existing files | Handling |
| --- | --- |
| `.dm` in `code/` and `interface/` | Keeps comments inside continued macros before the backslash. |
| JS, JSX, TS and TSX in `tgui/` and `tools/build/` | Uses JSX comments between elements and checks that code and rendered text stay the same. |
| YAML in `.github/workflows/` and `.github/actions/` | Uses `#` comments outside multiline values, including embedded scripts. |

New, deleted and renamed files, modular directories, modular UI headers,
vendored and minified UI files, TGUI public assets and the local proc optimizer
are outside the automatic check. Mark other upstream edits by hand.

From the repository root in Git Bash or a Unix shell, preview the exact edits
without changing any files or running MapMerge.

```sh
tools/bootstrap/python -m hooks.precommit --check
```

To apply the fixes before committing, run the command without `--check` and
review `git diff --cached`. Separate unstaged edits stay unstaged. If they
overlap a tag, set those edits aside or tag the staged lines by hand.
If a file needs manual tags, the hook warns, leaves that file as staged and
continues with the others. The read-only check still reports every problem.
You can commit a correction from CI even if a local warning refers to the
untagged version in your last commit.

### Format on save

Leave Biome enabled. The hook uses blocks when a long declaration may wrap
or a JSX comment could move between similar siblings. If a warning names
a moved comment, put the entire changed expression inside the markers.
Preserve any spaces rendered between JSX elements.

After installing the usual TGUI dependencies, run the same read-only check
as CI from the repository root in Git Bash or a Unix shell.

~~~sh
tools/bootstrap/python -m hooks.precommit --check --check-biome
~~~

CI runs the repository's Biome formatter once on temporary copies of
changed, tagged JS, TS, JSX and TSX files covered by its configuration.
It verifies that the saved code, explanations and marker placement survive
and that a second hook pass needs no changes. Ordinary commits do not
require Biome.

### Manual examples

A new line ends with `// @mod ADDITION`. For a replacement, keep the full
upstream line after `WAS:`. Use separate blocks for a deletion and its
replacement. Omit the block you don't need.

```dm
enabled = TRUE // @mod ADDITION
limit = 20 // @mod WAS - Larger crew: limit = 10

/* // @mod REMOVAL START
old_setup()
old_start()
*/ // @mod REMOVAL END
// @mod ADDITION START
new_setup()
new_start()
// @mod ADDITION END
```

Keep block markers on separate lines and avoid nesting. For a reason that
contains a colon, use `// @mod - Crew: security - WAS: limit = 10`.
Keep strings and doc comments intact. In a continued macro, put the note
before the backslash, as in `step() /* @mod ADDITION */ \`. In JSX use
`{/* @mod ADDITION */}` between elements. In workflows put `#` markers
outside the entire `run: |` field. For an optimized call, avoid comments
before the first argument. Apply tags before checking optimizer fingerprints.

### Upstream ports and CI

Merges, squash merges, rebases, cherry-picks and reverts skip automatic
tagging while in progress. MapMerge still checks staged maps, except during
a merge commit. If MapMerge fails, the generated tags stay staged for review.

CI checks a pull request against the first parent of the tested merge.
The job summary shows each complete correction, or the actual change and
the reason it needs review. The initial migration establishes the baseline.

Both `Manual Mirror` and `TG Mirror Batch` skip this comparison. Hook tests
still run. The labeler looks for a numbered TG commit and a matching
automatic changelog from `tgstation-ci[bot]`. That pair alone is a manual
mirror. Additional commits make it a batch. For ports without a matching
pair, apply the appropriate label and rerun the job. Removing an automatic
mirror label restores the check. CI uses the same detection while it waits
for the labeler.

```sh
tools/bootstrap/python -m hooks.precommit --check --base origin/master
tools/bootstrap/python -m unittest hooks.test_mod_tags hooks.test_tsx_tags hooks.test_workflow_tags hooks.test_precommit hooks.test_directives hooks.test_biome
node tools/pull_request_hooks/autoLabel.test.js
node tools/pull_request_hooks/tgMirror.test.js
```

## Adding New Hooks

New Git [hooks] may be added by creating a file named `<hook-name>.hook` in
this directory. Git determines what hooks are available and what their names
are.

New Git [merge drivers] may be added by adding a shell script named `<ext>.merge`
and updating `.gitattributes` in the root of the repository to include the line
`*.<ext> merge=<ext>`.

Adding or removing hooks or merge drivers requires running the install script
again, but modifying them does not. See existing `.hook` and `.merge` files for examples.

[hooks]: https://git-scm.com/book/en/v2/Customizing-Git-Git-Hooks
[merge drivers]: https://git-scm.com/docs/gitattributes#_performing_a_three_way_merge
[mapmerge2]: ../mapmerge2/README.md
[fix icon conflicts]: https://tgstation13.org/wiki/Resolving_icon_conflicts
[fix map conflicts]: https://tgstation13.org/wiki/Map_Merger
