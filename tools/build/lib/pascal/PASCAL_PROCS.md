# Proc names and memory use on deployments

## Memory use at startup

DreamDaemon uses **12 bytes per type** for each proc name. This includes names that the type inherits. If a type overrides a proc, the name still occurs only once.

If a name contains one or more underscores, BYOND adds a second entry for [legacy verbs](https://www.byond.com/forum/post/2993498). The two entries use **24 bytes per type**. A PascalCase name has no underscores. The new name saves 12 bytes per type. For example, one `/datum` proc on 65,536 types saves **768 KiB**.

The deployment build used **394.1 MiB (38.2%)** less private memory than master at startup. It used 4,269 PascalCase aliases and moved 229 methods to global procs. The comparison includes the modular changes on this branch.

We measured private memory before the subsystems started on Windows with BYOND 516.1689. The table shows the median of three starts per build.

| Configuration | Private memory |
| --- | ---: |
| Master (`cd23083f7da`) | 1,030.76 MiB |
| Deployment | 636.62 MiB |

In a separate test, the PascalCase aliases alone saved **289.5 MiB**.

## How the preprocessor changes names

The [preprocessor](index.ts) reads the game code and both modular source trees. It selects procs that many types inherit. The proc, its overrides and its callers use the same alias.

For example, `ui_act` becomes `UiAct`. If `GetTemperature` already exists, the preprocessor tries `GetTemperature2` for `get_temperature`. It increases the number until it finds a free name.

Most aliases use `#define`. If a variable shares a proc name, the preprocessor changes only the proc references in a temporary file.

The native pathfinder calls `get_nav_cost_flags`, `nav_blocker_can_pass` and `nav_bake` by name. These three procs keep their source names.

## How a method becomes a global proc

A PascalCase method still costs 12 bytes per type. The [preprocessor](globals.ts) removes this entry when it moves the method to a global proc. The first argument supplies the original object.

The preprocessor examines all three source trees and the unit tests. It moves a method only if all three conditions are true.

- The owner and definition match the [review record](reviewed.ts).
- No type overrides the method.
- The preprocessor can change all uses of the method.

Each record lists the owner, a hash and the members that the method uses without an explicit `src`. The preprocessor converts line breaks to LF and takes the first 16 hexadecimal digits of the SHA-256 hash of the definition.

If the hash changes, the build prints the new hash and keeps the method on the object. Examine the members, macros and default arguments before you update the record. A nested macro, a literal proc name or an unsupported reference can also prevent a move.

The preprocessor adds line continuations to calls that span several lines. It keeps the method on the object if a comment or a multiline string makes this change unsafe.

If `tool` is null, `tool?.play_tool_sound(owner)` skips the argument. An ordinary call on null evaluates the arguments once and raises an error in the caller. The preprocessor leaves `find_tool()?.play_tool_sound(owner)` intact so that `find_tool()` runs only once.

A callback uses the original object and its arguments. The build records the owner of each moved method so that DM can reject a call on the wrong type.

Only one helper reads the pronoun table. The preprocessor can replace that lookup with direct calls. If the table changes or another reader uses it, the original lookup stays in place.

An override affects only the method that it replaces. In this example, a module overrides `set_light_power`. The wrapper can still move to a global proc. The object selects the correct override.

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
