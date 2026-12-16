# Atmospherics with Dogmos

For commands and examples, see [the build and update guide](readme.md).
For the stock engine, see [Atmospherics](../../../code/modules/atmospherics/Atmospherics.md).

## Who owns each part

Dogmos runs inside 32-bit DreamDaemon. The native library shares the address space of the game.
Rust stores gas amounts, temperature and volume. DM controls the order of work and the effects that players see.
Use the mixture API. Never store a second copy of live gas state or use `_extools_pointer_gasmixture` as game data.

| File | Responsibility |
| --- | --- |
| [engine.patch](patches/engine.patch) | Changes to the upstream air subsystem and master controller for the native build |
| [air.dm](code/air.dm) | Air cycle state, work limits, health checks and callbacks |
| [gas_mixture.dm](replacements/gas_mixture.dm) | Gas operations and the native handle for each mixture |
| [immutable_mixtures.dm](replacements/immutable_mixtures.dm) | Space and planetary gas sources |
| [reactions.dm](replacements/reactions.dm) | Reaction rules and DM effects |
| [dogmos_kennel.dm](code/dogmos_kennel.dm) and [events](code/dogmos_kennel_events.dm) | Kennel, diagnostic data, pins and overlays |
| [Recovery](../../master_files/code/controllers/subsystem/air.dm) | Transfer of work in progress and native graph state after the parent call |
| `aphelion-dogmos/src/gas/` | Gas data, reactions and numerical operations in Rust |
| `aphelion-dogmos/src/turfs/` | Flow, pressure and heat transfer in Rust |

The [ownership guide](../../../docs/agent/dogmos-integration.md) lists the exceptions for native files.
Keep generated files intact. When you add or remove a source file, update the sorted includes in `tgstation.dme`. Keep the replacements out of this list.
The unit test index includes the fusion tests. Do not add them directly to the project file.

## One air cycle

The normal interval for `SSair` is half a second. It can pause when it uses its time budget.
The next call resumes at the saved position.

1. Update adjacent turfs and pipe networks after a change to the map.
2. Process pipe networks and machines.
3. Check active turfs in batches. Run the native flow calculation.
4. Process hot spots and their effects.
5. Update groups of low-pressure turfs.
6. Equalize pressure. Apply movement from high pressure after the flow results arrive.
7. Start heat transfer through walls, doors and other blocked paths.
8. Process atoms that need an exposure check.

The active turf list tracks changes to the map, exposure and activation.
The native graph calculates gas flow. `planet_share_ratio` limits exchange with a planetary source.
The three phases use separate state.

| Phase | Work |
| --- | --- |
| `DOGMOS_ACTIVE_MAINTENANCE` | Check up to `DOGMOS_ACTIVE_TURFS_WALK_BATCH_SIZE` entries per batch. Save the cursor. |
| `DOGMOS_ACTIVE_NATIVE` | Complete the selected native stages. |
| `DOGMOS_ACTIVE_SETTLEMENT` | Finish queued callbacks and visual updates before the next cycle. |

The pressure pass and the heat worker can finish at different times. Keep their flags and cursors separate.
`REALTIMEOFDAY` accounts for midnight. A quick return from a worker request does not measure the cost of that work.
The legacy `dogmos_async_stages` option has no effect on the in-process engine.

## Gas and heat

`SSdogmos` registers each gas type and its string ID once. Reuse these IDs.
Use `get_moles`, `set_moles` and `adjust_moles` inside the native adapter.
Use `remove`, `copy_from`, `share`, `react` and `return_pressure` through the DM interface.
`archive()` has no effect in Dogmos. The native engine saves the state it needs.
Equipment can still use `share()`.

Pressure follows the ideal gas law. Temperature and heat capacity determine thermal energy.
Keep the same units and rounding rules for transfers. Empty mixtures must have finite values.
For immutable mixtures, load the initial gas before finalization. A read or copy must leave the source intact.
Never modify an immutable source through a transfer, reaction or setter.

`TurfHeat` transfers heat between turfs. Update its graph after a change to a connection or its conductivity.
`thermal_conductivity` controls heat transfer. `heat_capacity` affects thermal mass and the melt threshold.
`atmos_superconductivity` marks directions that can conduct heat through a blocked path.
`process_turf_heat()` starts a limited pass. Callbacks update DM temperatures and remove stale nodes.

## Reactions and diagnostics

`SSdogmos` registers reactions in priority order. Both paths check hypernoblium suppression.
Use the existing DM setters, signals and logs for gameplay effects.
Only the main thread can resolve game objects. Check each target again after a delay.
Use weak references for targets that can disappear.

Experimental fusion requires the startup flag and native support.
Turfs, portable containers, tanks and pipe networks retain their normal reaction schedules.
A mixture gets at most one opportunity every two seconds. Missed opportunities do not accumulate.
Keep the owner active while an eligible mixture waits.
A suppressed container cannot run fusion. HFR internal mixtures stay separate.
Only a mixture that enters fusion or has an HFR exclusion needs a `dogmos_fusion` record.
The analyzer reports current status and recent instability. Kennel inspection never runs a reaction.

`SSair.diagnostics` stores event histories, pins, costs and jump targets.
Keep `kennel_profile_reactions` and `kennel_high_cost_ms_threshold` on `SSair`.
The Rust reaction hook reads both fields there. Other thresholds belong to `SSair.diagnostics`.
Recovery transfers the same datum. The explosion and cost callbacks on `SSair` remain available to native code.
Each viewer has a separate tab, search and page.
A page checks at most 250 registry entries. The search applies to that page.
A page, search or tab change causes a new query. A hidden panel does no search.

Kennel samples process metrics at most once per second for all viewers.
Slow mode updates the panel every fourth air cycle.
A pin can expire or move even if nobody has the panel open. Manual pins have no time limit.
A turf keeps its overlay until the last pin leaves. A deleted target has no jump action.

## Idle machines

| Device | Wake or cleanup event |
| --- | --- |
| Pumps and other components | A control or power change, a node rebuild or pipe network reconciliation |
| Heat exchange pipes | Initial setup, a turf change or a pipe network change |
| Pipe meters | Reconciliation of the target pipe. A target change or deletion removes the old registration. |
| Firelocks | Periodic checks for pressure, temperature and the alarm hold interval |

Use the subsystem helper to remove a machine from the list.
Keep the meter list on the target pipe only while a meter needs it.

## Changes to the engine

Check handles and inputs before a native call. Acquire mixture locks in a consistent order by slot.
Scale rates by `seconds_per_tick`. Reuse batch buffers.
Keep routine metrics cheap. Use the MC tab for stage costs and Kennel for individual events.
For a formula change, state the units and what the formula conserves.
Test the math in Rust. Test its first visible effect in DM.

Release native memory at the final world deletion or reboot.
Map tasks can resume after `Master.Shutdown()`. `FinishTestRun()` also yields before world deletion.
Keep the shutdown guard so repeated calls remain safe.
Follow [the test guide](../../../docs/agent/dogmos-verification.md) before release.
