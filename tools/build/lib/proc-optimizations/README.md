# Deployment Proc Optimizations

## Memory use at startup

DreamDaemon uses **12 bytes per type** for each proc name. This includes names that the type inherits. If a type overrides a proc, the name still occurs only once.

If a name contains one or more underscores, BYOND adds a second entry for [legacy verbs](https://www.byond.com/forum/post/2993498). The two entries use **24 bytes per type**. A PascalCase name has no underscores. The new name saves 12 bytes per type. For example, one `/datum` proc on 65,536 types saves **768 KiB**.

At startup, the deployment build used **393.0 MiB less private memory** than master. This was a **38.1% decrease**. The build used 4,269 PascalCase aliases and moved 229 methods to global procs.

We measured both builds on Windows with BYOND 516.1689 before the subsystems started. The table shows the median of two starts per build. The comparison includes the modular changes. It does not predict peak memory use in a round.

| Configuration | Private memory |
| --- | ---: |
| Master (`cd23083f7da`) | 1,030.61 MiB |
| Deployment | 637.63 MiB |

In a separate test, the PascalCase aliases alone saved **289.5 MiB**.

## How the preprocessor changes names

The [preprocessor](index.ts) reads the game code and the `modular/` tree. The comparison report also supports older revisions with separate modular directories. It selects procs that many types inherit. The proc, its overrides and its callers use the same alias.

For example, `ui_act` becomes `UiAct`. If `GetTemperature` already exists, the preprocessor tries `GetTemperature2` for `get_temperature`. It increases the number until it finds a free name.

Most aliases use `#define`. If a variable shares a proc name, the preprocessor changes only the proc references in a temporary file. If a macro makes the reference ambiguous, the proc keeps its source name.

The native pathfinder calls `get_nav_cost_flags`, `nav_blocker_can_pass` and `nav_bake` by name. These three procs keep their source names.

## Maintenance

New methods need no alias list. The preprocessor selects names with underscores on `/datum`, `/atom`, `/atom/movable` and types with at least 50 type paths. A variable or a type path can share a method name. In that file, the preprocessor changes only the proc references.

If external code calls a method by name, add the name to `excluded` in [index.ts](index.ts). Add a regression test to [aliases.test.ts](aliases.test.ts). For DM calls, use `PROC_REF` or `TYPE_PROC_REF` when possible. The preprocessor cannot find all names that code assembles at runtime.

CI compares both revisions with the same preprocessor. It lists only names that occur in the production compiler tree. The job summary shows lost optimizations, their causes and new candidates for global procs. The `proc-optimization-report` artifact contains the full list. If the report or its upload fails, CI still tests the deployment build. Compilation, the compiler tree comparison and the deployment tests remain required.

The estimates use source paths. Conditional code and changes to `parent_type` can affect the actual savings.

To list all candidates locally, run `bun tools/build/lib/proc-optimizations/report.ts`. To compare two revisions, append the path to the base checkout. The command writes `artifacts/proc-optimizations/report.json`. The report does not change the deployment plan.

Before you approve a global proc, examine the definition, implicit members, macros, default arguments and callers. Only [reviewed.ts](reviewed.ts) permits a move.

## How a method becomes a global proc

A PascalCase method still costs 12 bytes per type. The [preprocessor](globals.ts) removes this entry when it moves the method to a global proc. The first argument supplies the original object.

The preprocessor examines the game code, modular features and overrides, and unit tests. It moves a method only if all three conditions are true.

- The owner and definition match the [review record](reviewed.ts).
- No type overrides the method.
- The preprocessor can change all uses of the method.

Each record lists the owner, a hash and the members that the method uses without an explicit `src`. The preprocessor converts line breaks to LF before it calculates the SHA-256 hash of the definition. It compares the first 16 hexadecimal digits with the record.

If the hash changes, the build prints the new hash and keeps the method on the object. Examine the members, macros and default arguments before you update the record. A nested macro, a literal proc name or an unsupported reference can also prevent a move.

The preprocessor adds line continuations to calls that span several lines. It keeps the method on the object if a comment or a multiline string makes this change unsafe.

If `tool` is null, `tool?.play_tool_sound(owner)` skips the argument. An ordinary call on null evaluates the arguments once and raises an error in the caller. The preprocessor leaves `find_tool()?.play_tool_sound(owner)` intact so that `find_tool()` runs only once.

Only one helper reads the pronoun table. The preprocessor can replace that lookup with direct calls. If the table changes or another reader uses it, the original lookup stays in place.

An override affects only the method that it replaces. In this example, a module overrides `set_light_power`. The wrapper can still move to a global proc. The object selects the correct override.

```mermaid
flowchart LR
  wrapper["Global wrapper"] --> range["Global set_light_range(receiver, range)"]
  wrapper --> power["receiver.set_light_power(power)"]
  wrapper --> color["Global set_light_color(receiver, color)"]
```

## Callbacks and source names

For a direct `PROC_REF` or `TYPE_PROC_REF`, the preprocessor can select `/datum/callback/compiled` at the call site. This subtype skips both table lookups if the method stays on the object. BYOND still selects the override when the callback runs.

Dynamic names and moved methods use the general callback. The owner table prevents a call on the wrong type. A moved method can take up to three non-text arguments directly. For text or longer argument lists, the callback uses a separate list to preserve named arguments.

A callback keeps the original object and arguments. With `TIMER_UNIQUE`, the source name and the compiled name give the same timer ID. If an admin edits a callback, the game uses the source name for the permission check.

Atom ProcCall, SDQL2, Lua and callbacks accept source names. The runtime log shows the original method name, type, file and line number.

Continuous integration compares the two compiler trees. It also runs the unit tests on the deployment build.

## Build options

TGS enables proc optimizations by default. Local builds leave them off. The preprocessor writes its files to `artifacts/proc-optimizations`. The original DM files do not change.

| Task | Instruction |
| --- | --- |
| Optimize procs in the local build menu | Select **Performance → Optimize procs**. |
| Optimize procs from the command line | Run `tools\build\build.bat dm -DDEPLOY_PROC_OPTIMIZATIONS`. |
| Use only PascalCase aliases | Set `DEPLOY_GLOBAL_PROCS=0` before a deployment or a local build with proc optimizations. |
| Disable proc optimizations on TGS | Set `DEPLOY_PROC_OPTIMIZATIONS=0` before the deployment. |
