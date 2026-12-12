# PascalCase proc names on deployments

DreamDaemon’s proc table uses **12 bytes per type** for each distinct proc name, including inherited names. For [legacy verb handling](https://www.byond.com/forum/post/2993498), BYOND stores a second 12-byte entry if the name contains one or more underscores. That brings the cost to **24 bytes per type**. Overriding a proc on a child type still counts as one name.

PascalCase removes the underscores and saves 12 bytes on every type that sees the proc. For example, renaming one `/datum` proc visible on 65,536 types saves **768 KiB**. Across the game, the change reduced DreamDaemon’s private memory at startup by **290 MiB (28.5%)** in a Windows test.

## How it works

Before DreamMaker runs, the [preprocessor](index.ts) scans the game and both modular trees for procs shared by many types. It uses the same alias for a proc, its overrides and their callers. For example, `ui_act` becomes `UiAct`. When a name is taken, the build tries numbered suffixes until it finds a free one. For example, `get_temperature` becomes `GetTemperature2` and so on.

Most aliases use generated `#define` directives. When a file also uses the same name for a variable, the build can rewrite just the proc references in a temporary copy. The source files stay unchanged.


Note: Some external code references procs by name and these must be preserved, for example: The native pathfinder calls `get_nav_cost_flags`, `nav_blocker_can_pass` and `nav_bake` by name, so all three keep their original spelling. A lookup table lets admin tools call renamed procs by their source names and shows those names in runtime logs.

TGS enables this automatically. For a local build, select **Performance → PascalCase proc names** or run `tools\build\build.bat dm -DDEPLOY_PASCAL_PROCS`.
