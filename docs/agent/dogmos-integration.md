# Dogmos integration and ownership

Dogmos changes how the game stores gas and processes the atmosphere. Keep the public DM interface and gameplay behavior.

## Ownership

DM owns game objects, turfs, mixture methods, the air schedule, machinery, pipe networks, logs and the user interface.
The native library runs inside DreamDaemon. It owns gas amounts, calculations, graphs and workers.
Keep one copy of the live gas state. Only the main thread can resolve game objects and apply gameplay effects.
Keep the order of callbacks. Check for deleted targets after a delay.

See [the build contract](dogmos-in-process.md) and [gameplay callbacks](dogmos-gameplay-events.md).

## Narrow fork-owned exception

Stock builds use `code/modules/atmospherics/gasmixtures/**` and `code/modules/atmospherics/environmental/**` directly. Keep those directories in sync with upstream. Dogmos builds replace only the files listed in [rules.json](../../modular_aphelion/modules/dogmos/rules.json). Maintain their native equivalents under `modular_aphelion/modules/dogmos/replacements/`. The generated-file exceptions are `code/__DEFINES/dogmos_bindings.dm` and `code/__DEFINES/dogmos_contract.dm`.

The exception excludes `code/controllers/subsystem/air.dm`, `code/modules/atmospherics/machinery/**`, gameplay, turfs, UI, build and deployment files.
Use `APHELION EDIT` for Meridian changes to inherited files outside the exception.
Keep existing `NOVA EDIT` markers. Use the generator for generated files.

Read [the build and update guide](../../modular_aphelion/modules/dogmos/readme.md) and [the Dogmos overview](../../modular_aphelion/modules/dogmos/atmospherics.md). The [stock atmosphere guide](../../code/modules/atmospherics/Atmospherics.md) covers the default build.

## Change rules

Test each changed proc at the first DM caller that uses its result.
Test the math in Rust. Test object lifetime and gameplay in DM.
Run the binding and contract checks after a change to a generated proc.
After a delay or external input, check handles, references, callback targets, numbers and permissions again.

Keep the diffusion, pressure and heat coefficients when you improve speed.
First record the results that must stay the same. Repeat the same workload before and after the change.
