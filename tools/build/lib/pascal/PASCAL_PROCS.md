# Proc names and memory use on deployments

## Memory use at startup

DreamDaemon uses **12 bytes per type** for each proc name. This includes names that the type inherits. If a type overrides a proc, the name still occurs only once.

If a name contains one or more underscores, BYOND adds a second entry for [legacy verbs](https://www.byond.com/forum/post/2993498). The two entries use **24 bytes per type**. A PascalCase name has no underscores. The new name saves 12 bytes per type. For example, one `/datum` proc on 65,536 types saves **768 KiB**.

The deployment build saved **376.8 MiB (37.0%)** at startup. The 4,269 PascalCase aliases saved **289.5 MiB**. The 224 global procs saved **another 87.3 MiB**.

The table shows the mean of two starts for each configuration on Windows with BYOND 516.1689. We measured private memory before the subsystems started.

| Configuration | Private memory |
| --- | ---: |
| No optimizations | 1,018.4 MiB |
| PascalCase only | 728.9 MiB |
| PascalCase and global procs | 641.6 MiB |

## How the preprocessor changes names

Before DreamMaker starts, the [preprocessor](index.ts) examines the game code and both modular source trees. It selects procs that many types inherit. It uses the same alias for the proc, its overrides and all calls to that proc.

For example, `ui_act` becomes `UiAct`. If the code already uses `GetTemperature`, the preprocessor tries `GetTemperature2` for `get_temperature`. It increases the number until it finds a free name.

The preprocessor uses `#define` for most aliases. If a variable has the same name as a proc, the preprocessor changes only the proc name in a temporary copy.

The native pathfinder calls `get_nav_cost_flags`, `nav_blocker_can_pass` and `nav_bake` by name. These three procs keep their source names.

## How a method becomes a global proc

After the name change, each type still needs one 12-byte entry for the method. The [preprocessor](globals.ts) can remove this entry. It changes the method to a global proc and passes the original object as the first argument.

The preprocessor examines all three source trees and the unit tests. It moves a method only if all three conditions are true.

- The owner and the method definition match the [review record](reviewed.ts).
- No type overrides the method.
- The preprocessor can change each use of the method.

Each record contains the owner, a hash and any members that the method uses without an explicit `src`. The preprocessor converts line breaks to LF. It uses the first 16 hexadecimal digits of the SHA-256 hash of the definition. If the hash changes, the build prints the new hash and keeps the method on the object. Check the members, macros and default arguments before you update the record.

The preprocessor also checks nested macros for references to the current object. An override, an unsupported proc reference or a literal name in a list can prevent a move. A callback can use the original name because the build records the owner of each method that it moves.

If `tool` is null, `tool?.play_tool_sound(owner)` skips the argument. An ordinary call on null evaluates the arguments once and raises an error in the caller. The preprocessor keeps `find_tool()?.play_tool_sound(owner)` on the object so that `find_tool()` runs only once.

Only one helper reads the pronoun table. The preprocessor can replace this lookup with direct calls. If the table changes or another reader uses it, the preprocessor keeps the original lookup.

For example, `set_light_range_power_color` calls three methods. If a module overrides `set_light_power`, the preprocessor can still move the other two methods and `set_light_range_power_color`. The original object selects the correct override for `set_light_power`.

```mermaid
flowchart LR
  wrapper["Global wrapper"] --> range["Global set_light_range(receiver, range)"]
  wrapper --> power["receiver.set_light_power(power)"]
  wrapper --> color["Global set_light_color(receiver, color)"]
```

Atom ProcCall, SDQL2, Lua and callbacks accept source names. The runtime log shows the original method name, type, file and line number.

Continuous integration compares the two compiler trees. It also runs the unit tests on the deployment build.

## Build options

TGS uses both optimizations automatically. A local build uses neither optimization by default. The preprocessor writes its files to `artifacts/pascal`. The original DM files do not change.

| Task | Instruction |
| --- | --- |
| Use both optimizations in the local build menu | Select **Performance → PascalCase proc names**. |
| Use both optimizations from the command line | Run `tools\build\build.bat dm -DDEPLOY_PASCAL_PROCS`. |
| Use only PascalCase on a deployment or in a local PascalCase build | Set the environment variable `DEPLOY_GLOBAL_PROCS=0` before the build. |
