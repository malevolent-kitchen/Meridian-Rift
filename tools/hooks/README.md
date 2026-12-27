# Git Integration Hooks

This folder contains installable scripts for Git [hooks] and [merge drivers].
Use of these hooks and drivers is optional and they must be installed
explicitly before they take effect.

To install the current set of hooks, or update if new hooks are added, run
`Install.bat` (Windows) or `tools/hooks/install.sh` (Unix-like) as appropriate.

If your Git GUI does not support a given hook, there is usually a `.bat` file
or other script you can run instead - see the links below for details.

## Hooks

- **Pre-commit**: Adds `@mod` tags to staged core DM edits and runs [mapmerge2] on maps.
- **DMI merger**: Attempts to [fix icon conflicts] when performing a Git merge.
- **DMM merger**: Attempts to [fix map conflicts] when performing a Git merge.

## Automatic DM edit tags

The existing Git pre-commit hook runs two independent tools. It tags staged
core DM edits and runs MapMerge for staged maps. When a commit includes both,
the tagger runs first. DM-only commits don't load MapMerge.

If you already installed the MapMerge hook, it points to
`tools/hooks/pre-commit.hook` in your checkout and picks up both tools automatically.
The installer also manages merge drivers and removes hooks it does not recognize.
Check for custom hooks before running it.

Stage your changes normally. For an existing file under `code/` or `interface/`,
the hook compares the staged DM source with `HEAD`. It skips new, deleted and
renamed files, paths under a `~` directory, and the modular trees. Use the
[modularization guide] for other languages and for manual edits.

Adjacent changes to separate definitions or assignments can each keep their
own original, even when you change both lines in one commit.

```dm
var/cooldown = 60 // @mod WAS: var/cooldown = 30
var/max_charges = 5 // @mod WAS: var/max_charges = 3
```

A further change to `cooldown` keeps the original value of 30. You can include
an explanation, as in `// @mod WAS - Timing: var/cooldown = 30`. A reason with
its own colon can precede the marker, as in `// @mod - Timing: cooldown - WAS: var/cooldown = 30`.

A new line gets `// @mod ADDITION`. When several lines form a single replacement,
keep the old code in a `REMOVAL` block and the new code in an `ADDITION` block.

```dm
/* // @mod REMOVAL START
if(ready)
	return TRUE
*/ // @mod REMOVAL END
// @mod ADDITION START
if(ready && has_charge)
	return consume_charge()
// @mod ADDITION END
```

Run these commands from the repository root in Git Bash or a Unix shell.

```sh
# Check the staged DM without changing the index or working files.
tools/bootstrap/python -m hooks.precommit --check

# Apply the hook before committing and inspect the staged diff.
tools/bootstrap/python -m hooks.precommit
git diff --cached

# Run the tagger and Git fixture tests.
tools/bootstrap/python -m unittest hooks.test_mod_tags hooks.test_precommit
```

The hook also updates your working files, preserving separate unstaged edits.
If those edits overlap a generated tag, set the conflicting edits aside or
add the tags manually. Stage only the intended changes, then retry. Use
`git add` followed by `git commit` without paths for commits that need tagging
or MapMerge. Git may use a temporary index for a path-specific commit.

If the hook cannot recover the original, it stops with a file and line number.
For multiline strings and continued macros, wrap the whole expression manually.
Keep the saved source intact. A line comment after a continuation backslash
can break the macro. Leave existing inline block comments in macros in place.

The proc optimizer skips a call if a comment comes before the first argument.
The hook marks arguments inserted immediately after a line ending in `(` with
individual inline tags. When replacing or deleting leading arguments in an
optimized call, mark the whole call manually. A multiline call on another
object can lose optimization from any comment within its argument list.

A merge, rebase, cherry-pick or revert in progress
skips automatic rewriting. If MapMerge fails after DM tagging, the generated
comments stay staged. Review the diff, fix the map, and retry.

[modularization guide]: ../../modular_nova/readme.md#non-modular-changes-to-the-core-code---important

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
