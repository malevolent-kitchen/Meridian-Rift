# In-process Dogmos

Dogmos runs inside 32-bit DreamDaemon. The engine shares the address space of the game.
It owns the gas data, gas and heat graphs, workers and callback queues.
DM schedules work. The main thread applies gameplay effects.

## Update the native library

Install the library, generated bindings, contract and lock from the same bundle.
Use a checkout of the Rust source at the revision in the lock.

| Platform | Library | Lock |
| --- | --- | --- |
| Windows | `dogmos.dll` | `dogmos.lock.json` |
| Linux | `libdogmos_in_process.so` | `dogmos-linux.lock.json` |

Linux needs glibc 2.34 or later. The container base supplies 2.35.

1. Replace the two paths in the first command with your bundle and Rust checkout.
2. Run both commands from the game directory.

```text
python -B tools/dogmos/sync_in_process.py --bundle <bundle> --native-root <native-checkout>
python -B tools/dogmos/verify_contract.py verify-installed --root .
```

3. Build with `BUILD.cmd -DUSE_DOGMOS` or a Dogmos RIFT profile. `BUILD.cmd` alone builds stock atmos.
4. Start a new world. Test initialization and the first gameplay effect separately.

Read the [update guide](../../modular_aphelion/modules/dogmos/readme.md) for changes to the DM interface.
Follow the [release checks](dogmos-verification.md) before deployment.
