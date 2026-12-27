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
When the hook cannot place a comment safely, it reports the file and line.
Keep multiline strings intact. For an optimized call, avoid comments before
the first argument and mark the whole call if necessary.

Merges, rebases, cherry-picks and reverts skip automatic rewriting while in
progress. If MapMerge fails, the generated tags stay staged for review.

CI runs the hook tests and compares the proposed merge to its base. The
first migration establishes the baseline for later comparisons. The job
summary shows the complete correction for each missing tag. For ambiguous
edits it shows the actual change and why it needs review.

```sh
tools/bootstrap/python -m hooks.precommit --check --base origin/master
tools/bootstrap/python -m unittest hooks.test_mod_tags hooks.test_tsx_tags hooks.test_workflow_tags hooks.test_precommit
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
