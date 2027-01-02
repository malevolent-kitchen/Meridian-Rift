# In-process Dogmos

Dogmos runs inside 32-bit DreamDaemon. The engine shares the address space of the game.
It owns the gas data, gas and heat graphs, workers and callback queues.
DM schedules work. The main thread applies gameplay effects.

## Deployment

| Platform | Library | Lock |
| --- | --- | --- |
| Windows | `dogmos.dll` | `dogmos.lock.json` |
| Linux | `libdogmos_in_process.so` | `dogmos-linux.lock.json` |

Build with [the Dogmos build tools](../../modular/modules/dogmos/readme.md) and deploy the target library beside `tgstation.dmb` and `tgstation.rsc`.
The current Linux library requires 32-bit glibc 2.34 or later. The repository Dockerfile builds stock atmos.
`tools/deploy.sh` copies the Linux library when present. Check the destination before starting DreamDaemon.

## Update the native libraries

Use Windows and Linux bundles built from the same Rust revision with identical source snapshots and DM bindings.
From the game directory, substitute the two bundle directories and the matching Rust checkout below.
Include `--companion-bundle` whenever the other installed platform would otherwise have different source or bindings.

```text
python -B tools/dogmos/sync_in_process.py --bundle <windows-bundle> --companion-bundle <linux-bundle> --native-root <native-checkout>
python -B tools/dogmos/verify_contract.py verify-installed --root . --all-targets
```

The installer updates the libraries, locks and generated `dogmos_bindings.dm` and `dogmos_contract.dm` together.
Normal builds verify the host target. `--all-targets` checks both libraries against their locks and the shared DM files on either host.

Run `python -B -m unittest discover -s tools/dogmos/tests -v` for the Python tooling.
Rebuild, start a fresh world on the target platform and check gas registration, the first affected gameplay action and shutdown.
Record [runtime qualification](native-artifacts.md#separate-qualification-evidence) separately from file verification and follow the [release checks](dogmos-verification.md).
