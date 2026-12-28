# Meridian Rift modularization guide

Aphelion builds on /tg/station. We keep features together and mirror upstream paths for overrides so reviewers can find affected code when we [mirror a pull request](mirroring_guide.md). If a fix applies to /tg/station itself, discuss it upstream first.

## Where files belong

Start by looking for an existing feature and the current upstream definition of anything you plan to change.

- **Feature code and assets** belong in `modular/modules/<module>/`. Keep new types, helper procs, icons, sounds and documentation together when they serve one feature.
- **Overrides** belong in `modular/overrides/`. Append the exact path of the file in the current /tg/station tree, including its filename. This applies to code and to replacement assets.
- **Shared assets** belong in `modular/resources/` when no single feature owns them. Use `modular/resources/icons/`, `modular/resources/sound/` or `modular/resources/html/`. Keep DM code out of these directories.

For example, a new camera icon belongs with the camera feature. Implants and organs both use `modular/resources/icons/hud/actions.dmi` alongside the upstream sheet of the same name. A replacement for the upstream sheet would go in `modular/overrides/icons/hud/actions.dmi`. Leave upstream binaries intact so future updates can still merge.

## Module folder layout

Choose a short, descriptive folder name. Use a consistent module ID such as `PHOTO_POSES` in your documentation so reviewers can find related changes. A feature that adds poses to photos might have these files.

```text
modular/modules/photo_poses/
    readme.md
    code/pose.dm
    icons/poses.dmi
    sound/shutter.ogg
```

Keep the layout shallow. Group files by purpose and use paths relative to the repository root in resource references, such as `'modular/modules/photo_poses/icons/poses.dmi'`. Use upstream paths for overrides. For example, [the lobby browser override](overrides/code/modules/lobby_menu/lobby_menu.dm) calls the theme and title helpers after the parent returns. Delete unused modular code.

Use the [module template](module_template.md) for your `readme.md` unless the feature is trivial. Include links to the original and significant follow-up PRs, a description, any changes outside the feature folder, shared defines and credits.

## Modular overrides

Search for an existing override of the same type and proc before adding one. **Normally, each shared proc has one override.** If two features need it, call both helpers from that override in the order they should run. Put each helper in the feature it serves. Preserve the parent's arguments, return value and side effects.

For example, /tg/station defines `/mob/living/get_photo_description` in `code/modules/mob/living/living.dm`. To add a note about a resting subject, the shared change goes in `modular/overrides/code/modules/mob/living/living.dm`.

```byond
/mob/living/get_photo_description(obj/item/camera/camera)
	. = ..()
	. += get_pose_caption()
```

The rule for what to say belongs in `modular/modules/photo_poses/code/pose.dm`.

```byond
/mob/living/proc/get_pose_caption()
	if(resting)
		return " [src] is resting."
	return ""
```

Here `. = ..()` keeps the existing description, including any held items. If the feature doesn't add a caption, the original text passes through unchanged.

Avoid copying a whole upstream proc to change a few lines. A small, marked core edit may be easier to maintain when the change must happen inside the proc. Profile the relevant workload before choosing an approach based on performance.

### Checking existing overrides

Run `python tools/modular/audit.py` from the repository root after staging moves. CI runs the same check. It flags tracked files in the old modular folders and checks every mirror path against the exact upstream spelling, even on a case-insensitive machine.

For a declaration report, use a plain compiler tree. The optimized CI build publishes this report as the `modular-overrides` artifact. To produce one locally in a shell that preserves UTF-8 output, use the same defines as the build you want to inspect.

```sh
DreamMaker -o tgstation.dme > plain.xml
python tools/modular/audit.py plain.xml --output overrides.json
```

The report groups repeated modular declarations by exact type and member. It includes core and feature locations in compiler order and separates generated global initializers. A repeated variable may be a declaration plus an assignment. A feature-specific wrapper can be useful when the feature owns a separate concern. Check early returns, signals, the arguments passed to `..()` and the value returned before combining wrappers.

Use `feature_hooks` to find feature-local procs and verbs that also have a definition in core. A hook specific to one feature may stay with that feature. If another feature needs the same proc, prefer a single override in the mirror that calls both helpers. Inspect `check_mirror_location` when a proc, verb or variable still has a mirror but its upstream definition has moved. The compiler only reports code active for this build. Check source for conditional code and inherited procs too.

### Updating an older branch

Move feature files from `modular_nova/modules/` or `modular_aphelion/modules/` to `modular/modules/`. For files from `master_files/`, find the current upstream path before choosing an override location. Update resource paths and resolve `tgstation.dme` conflicts by keeping the consolidated include list and adding your branch's includes in order.

When deploying, check private `config/nova/interactions/` files for old paths in `sound_possible`. Back up the files and update those paths when the new build goes live.

### Upstream changes

When upstream moves or renames a file, move its override to match and update the includes and resource paths. If upstream splits a file, follow each definition to its new location. Check for duplicate overrides and resolve conflicts by hand. For a TG mirror, update the saved original to match the incoming TG code. For ordinary local edits, keep the original intact. See [upstream ports and CI](../tools/hooks/README.md#upstream-ports-and-ci).

## Non-modular changes to the core code

List each upstream file and the affected procs or variables in your feature README. Keep existing explanations and saved originals.

Follow [the hook instructions](../tools/hooks/README.md) to set up the `@mod` hook. Check for custom hooks and merge drivers before installing. Stage your changes and run `git commit` without paths. The hook covers edits to existing core DM files, including continued macros, supported TGUI and build files, and GitHub workflows and actions. Review the diff before pushing. If the hook warns about a file or skips it, review the [manual examples](../tools/hooks/README.md#manual-examples) and add any missing tags before pushing.

### Defines

Put shared Aphelion defines in `code/__DEFINES/~aphelion_defines/` so BYOND loads them before their callers. For a define used in just one file, declare it at the top and add `#undef MY_DEFINE` at the end.

### Maps

Keep upstream maps intact. Use the simple area automapper to place a single item in a suitable location. For a room or larger section, use a template and set its starting coordinates in `automapper_config.toml`. Avoid separate `_aphelion` map versions.

### Modular TGUI

Place interfaces in `tgui/packages/tgui/interfaces/`. Follow the [core edit instructions](#non-modular-changes-to-the-core-code) for upstream UI changes and check that JSX comments stay out of the rendered interface.

Start each new Aphelion UI file with this header on line one.

```js
// THIS IS AN APHELION UI FILE
```

This header and `// THIS IS A NOVA SECTOR UI FILE` both identify an entire modular UI file. Individual lines need no `@mod` comments.

## Before opening a pull request

Build the game and test the feature locally before requesting review. For a shared proc, check the original behavior and each feature that calls through it. In the photo example, take pictures of standing and resting subjects, including one holding an item. Check that the description still lists the item and that the caption appears only once.

Include test results in your PR. Reserve test merges for checks that require a larger session than you can run locally.
