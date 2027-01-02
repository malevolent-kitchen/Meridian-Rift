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
| [air.dm](code/air.dm) | Air cycle state, active turf walks and machinery polling |
| [dogmos.dm](code/dogmos.dm) | Native identity, gas registration, callback error reporting and shutdown |
| [gas_mixture.dm](replacements/gas_mixture.dm) | Gas operations and the native handle for each mixture |
| [immutable_mixtures.dm](replacements/immutable_mixtures.dm) | Space and planetary gas sources |
| [reactions.patch](patches/reactions.patch) | Changes to stock gas IDs, reaction registration and hotspot handling |
| [reactions.dm](code/reactions.dm) | Native reaction priorities and requirements, fire callbacks and hotspot refresh |
| [dogmos_kennel.dm](code/dogmos_kennel.dm) and [events](code/dogmos_kennel_events.dm) | Kennel, diagnostic data, pins and overlays |
| [Recovery](../../overrides/code/controllers/subsystem/air.dm) | Restore the air cycle and diagnostics while [SSdogmos](code/in_process_backend.dm) retains the native arena |
| `aphelion-dogmos/src/gas/` | Gas data, reactions and numerical operations in Rust |
| `aphelion-dogmos/src/turfs/` | Flow, pressure and heat transfer in Rust |

The [ownership guide](../../../docs/agent/dogmos-integration.md) lists the exceptions for native files.
Keep generated files intact. When you add or remove a source file, update the sorted includes in `tgstation.dme`. Keep the replacements out of this list.
The unit test index includes the fusion tests. Do not add them directly to the project file.

## One air cycle

`SSair` normally runs every half second. Each call, including a resumed call, first handles pending adjacency and pipe network rebuilds.

1. Process pipe networks and atmos machinery.
2. Copy the active turf list. Expose each live active turf to its air and wake neighbors with different conditions.
3. Run native diffusion once on the gas graph. `share_max_steps` defaults to four and `planet_share_ratio` limits exchange with planetary sources.
4. Drain callbacks. Walk the same snapshot again to retire settled turfs that did not react, update visuals and sample reactions.
5. Process hotspots, then low-pressure groups. Run the separate pressure equalization pass if enabled.
6. Drain pressure and breach callbacks before moving objects.
7. Submit turf heat work. If the worker is busy, defer submission until the next tick.
8. Process atoms awaiting exposure checks and update Kennel.

`dogmos_active_cursor` saves progress through each walk. `dogmos_native_dispatched` prevents a second diffusion call when DM resumes callback processing or visual updates.
Diffusion and both pressure passes wait for at least 1 ms of remaining budget before starting.
Diffusion can run fewer steps under load. Each pressure pass consumes its work list even on timeout.
Unfinished pressure work is lost for that cycle. The next cycle builds fresh lists.

`SSair` requires successful gas registration. At the start of a new cycle it stops and alerts admins if the native panic count has changed or a callback could not be queued.
Check `dogmos_panic.log` and restart DreamDaemon after a native failure.

## Gas and heat

`SSdogmos` registers each gas type and its string ID once. Reuse these IDs.
Use `get_moles`, `set_moles` and `adjust_moles` inside the native adapter.
Use `remove`, `copy_from`, `react` and `return_pressure` through the DM interface.
`archive()`, `assert_gas()`, `assert_gases()` and `garbage_collect()` need no work in DM.
`add_gas()` and `add_gases()` reset the named amounts to zero.

Pressure follows the ideal gas law. Temperature and heat capacity determine thermal energy.
Stock turf sharing can chill gas as it fills an empty tile. In Dogmos, expansion into vacuum alone preserves the gas temperature.
Heat transfer and reactions can still change it.

Planetary sources load their gas before becoming immutable. Gas string parsers skip unknown IDs.
`remove(amount)` and `remove_ratio(ratio)` sample the requested share at the source temperature and composition without depleting the planet.
Space returns an empty space mixture. Finalized sources reject writes and reactions.

Turf heat and gas flow have separate graphs. `thermal_conductivity` controls heat transfer and `heat_capacity` affects thermal mass and the melt threshold.
On an open turf, a set bit in `atmos_supeconductivity` **blocks** conduction across an air barrier.
`sync_dogmos_adjacency()` sends the blocked mask `(ALL_CARDINALS | UP | DOWN) & ~conductivity_directions()`.
Only cardinal directions can conduct through the turf heat graph. Vertical gas connections follow their own rules.

## Reactions

The build converts and patches the stock reaction, gas type and fire files.
`SSdogmos` translates gas keys and temperature requirements, then registers reactions in priority order.
DM and native reactions respect hypernoblium suppression. Only the main thread resolves game objects and applies effects.
Use weak references for delayed targets and check them again before use.

## Mixture fusion

[Experimental fusion](code/mixture_fusion.dm) is off by default. Enabling `dogmos_mixture_fusion` requires native support and a world restart.
Open turfs, portable containers, tanks and pipe networks use their usual reaction schedules.
Immutable mixtures, suppressed containers and the HFR's internal fuel and moderator mixtures cannot run fusion.

Each mixture may attempt one step every two seconds. Admission starts the cooldown even if the calculation fails. Missed steps never accumulate.
Tanks, portable containers and pipe networks can stay active while an admitted mixture remains eligible.
The analyzer shows fusion only when enabled. It reports instability only if the mixture still qualifies and completed a step within the last two seconds.
Kennel inspection never runs a reaction.

## Diagnostics

`SSair.diagnostics` stores event histories, pins, costs and jump targets.
Keep `kennel_profile_reactions` and `kennel_high_cost_ms_threshold` on `SSair`.
The Rust reaction hook reads both fields there. Other thresholds belong to `SSair.diagnostics`.
Recovery transfers the same datum with its login and explosion listeners. Native reaction costs still arrive through `SSair`.
Each viewer has a separate tab, search and page.
A page checks at most 250 registry entries. The search applies to that page.
A page, search or tab change causes a new query. A hidden panel does no search.

`cost_fdm` measures the native turf call, including post-processing and planetary exchange. It is already included in `cost_turfs`.
Machine profiling is opt-in and stops when the last Kennel window closes.
Each reaction of interest is sampled at most once per area per air cycle.
Each recent history holds 200 entries and the round event log accepts up to 10,000 entries.
Kennel samples process metrics at most once per second for all viewers.
Slow mode updates the panel every fourth air cycle.
A pin can expire or move even if nobody has the panel open. Manual pins have no time limit.
A turf keeps its overlay until the last pin leaves. A deleted target has no jump action.

## Machinery and exposure

Pumps, vents, heat exchange pipes and meters use their normal processing rules.
Native mixing can change gas on a sleeping turf without sending `COMSIG_TURF_EXPOSE`.
Three devices supplement exposure signals with checks on the machinery schedule, normally every two seconds.

- An air alarm with an assigned area samples its linked sensor's turf or its own turf.
- An enabled vent scrubber calls `atmos_conditions_changed()` to reevaluate its local air.
- A firelock polls adjacent cardinal turfs for a change from safe to unsafe and rechecks known problems. A mapped cold or thin room alone does not trigger a new alarm from polling. The row checks its other sides before clearing the last local hazard.

`consider_firelocks()` wakes the open turfs on the reported edge. Local conditions determine whether a door closes.
Brief changes can pass between polls. Other exposure listeners, including windows and lights, can still miss changes on sleeping turfs.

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
