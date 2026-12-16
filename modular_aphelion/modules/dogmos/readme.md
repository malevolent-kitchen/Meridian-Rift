# Dogmos integration

Module ID: `DOGMOS`

Stock atmos is the default. To use Dogmos, select `USE_DOGMOS` at build time.
Rebuild and restart the world after each change. A live world keeps its engine.

| Build | Stock atmos | Dogmos |
| --- | --- | --- |
| Windows | `.\BUILD.cmd` | `.\BUILD.cmd -DUSE_DOGMOS` |
| Build flag picker | Clear **Dogmos** | Select **Performance → Dogmos** |
| RIFT compile (optional) | `.\RIFT.cmd compile --mode fast` | `.\RIFT.cmd compile --mode fast --profile dogmos` |
| RIFT tests (optional) | `.\RIFT.cmd test --profile ci` | `.\RIFT.cmd test --profile dogmos-ci` |
| Linux | `tools/build/build.sh dm` | `tools/build/build.sh dm -DUSE_DOGMOS` |
| TGS | Leave `USE_DOGMOS` unset | Set `USE_DOGMOS=1` in the build environment |

If you open `tgstation.dme` directly, DreamMaker uses stock atmos.
A Dogmos build checks the native files and makes temporary copies under `artifacts/dogmos`.
Only the build uses those copies. Edit the original DM files.
TGS writes the project file in its disposable checkout.

The two RIFT test profiles load different map levels.
`ci` loads all levels. `dogmos-ci` skips Lavaland and the space levels.
Use the same levels for both engines when you compare speed or memory.

## Add an atmos call

Write normal DM. Include a new file in the project as usual.
You do not need a Dogmos file list or a flag around your code.

```dm
/obj/example/proc/warm_air(datum/gas_mixture/sample)
	sample.temperature += 5
	sample.adjust_gas(/datum/gas/oxygen, 2)
	return sample.moles[/datum/gas/oxygen]
```

Both engines have `set_gas`, `adjust_gas`, `set_temperature`, `return_pressure` and `has_gas`.
Prefer these calls when they do what you need.

The converter uses the declared type. It can find a mixture in another file or on a parent type.
It recognizes arguments, local variables, static variables and fields such as `tank.air_contents`.
It also recognizes typed lists such as `pipe.airs[i]` and `tanks[i].air_contents`.
It converts reads and separate assignments to `temperature`, `volume` and `moles[gas]`.
It also handles `+=`, `-=`, nested gas keys and calls that span several lines.
A direct loop over `sample.moles` gets a list of gas IDs or a copy with amounts.

If the type is unclear, give the mixture a local name. Use one assignment per statement.

```dm
var/datum/gas_mixture/sample = target.return_air()
if(sample)
	sample.set_temperature(max(sample.temperature, T20C))
```

Use a gas type path as the key. For a presence check, use `has_gas`.
A missing key can give null in stock atmos and zero in Dogmos.
A saved copy of a gas list cannot change the native mixture.
Review saved lists, macros, cleanup calls and writes inside expressions by hand.
The converter cannot determine which branch of a conditional declaration DreamMaker selects.
If a type changes between branches, use the shared methods. DreamMaker can reject a field that has no native equivalent.

## After a change to DM

Run `bun test ./tools/dogmos`. Build both ways. Run the tests for the affected feature.
For a quick check, add `--focus /datum/unit_test/gas_mixture_member` to either RIFT test command above.

| What changed | What to do |
| --- | --- |
| An ordinary caller | No converter edit is necessary if the type and operation are clear. |
| Code next to a patch | Build again. Each old block must match once, in order. Line numbers can change. |
| A block in a patch | Follow the steps below. Check when the caller runs, even if the block still matches. |
| An engine file in [rules.json](rules.json) | Compare the upstream change with the file in [replacements](replacements). Port the relevant behavior and add a test. Then copy the hash from the error into the rule. |

The build converts the code before it applies [patches](patches).
If a block fails, the error gives the file, patch and block number.

1. Run `bun tools/dogmos/preprocess.ts --before code/path/to/file.dm`.
2. Find the file in the named patch. Each `@@` starts a block.
3. Match the old lines and nearby context to the command output. Keep upstream changes.
4. Use a space for context, `-` for a line to remove and `+` for a line to add.
5. If the converter now does the work, remove the block.
6. Build and test both engines again.

## After a native update

Install the library, generated bindings, contract and lock together.
Follow [the native update guide](../../../docs/agent/dogmos-in-process.md).
Run `python -B tools/dogmos/verify_contract.py verify-installed --root .` on each target platform.
Do not edit generated files by hand.

If a native method changes, adapt [the mixture API](replacements/gas_mixture.dm) first.
If its DM interface stays the same, callers usually need no change.
Edit [the converter](../../../tools/dogmos/gas.ts) only if the translation must change.
Add a case to [its tests](../../../tools/dogmos/gas.test.ts).
The contract check finds mismatched files. Test the first gameplay caller to catch changes to the physics.

## Engine details

Read [the atmosphere guide](atmospherics.md), [ownership rules](../../../docs/agent/dogmos-integration.md) and [test guide](../../../docs/agent/dogmos-verification.md).
If you use RIFT, see `modular_aphelion/tools/dogmos_performance/README.md` for comparisons.

The experimental `dogmos_mixture_fusion` startup flag is off by default.
It requires native support. Keep it off until gameplay review and tests establish a useful range.
It excludes HFR internal mixtures. Restart the world after a flag change.
The native project records the provisional constants in `docs/agent/fusion-profile.md`.

## Origins

PR [Meridian-Rift #3](https://github.com/malevolent-kitchen/Meridian-Rift/pull/3) builds on [the original integration](https://github.com/Aphelion-Moon/Meridian-Rift/pull/138).

The engine derives from [Putnam3145/auxmos](https://github.com/Putnam3145/auxmos). The native source is in [Aphelion-Dogmos](https://github.com/Aphelion-Moon/aphelion-dogmos).
