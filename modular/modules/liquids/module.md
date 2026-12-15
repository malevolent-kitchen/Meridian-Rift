## Deep water

Module ID: LIQUIDS

### Description

A spill has a volume in reagent units (u). On a flat deck, 10 u raises the surface by one height unit.
A raised floor holds less water than a lower floor under the same surface.

| Depth on a flat floor | Effect |
| --- | --- |
| Below 80 u | Puddle |
| 80 u | Ankle depth |
| 190 u | Waist depth |
| 290 u | Shoulder depth |
| 390 u | Full immersion for a person on foot |

Water changes tint between these thresholds. To see floor ripples, enable **Deep water refraction**
under **Gameplay**. The default is off. The preference affects the client only.

#### Map setup and admin controls

- Place `/obj/effect/spawner/liquids_spawner/region` on an enclosed floor. Set `level` to the
  absolute surface height. The default of 19 gives 190 u on a flat deck and 90 u on a ledge at 10.
- Use **Flood Here to Level** to fill a room or raise a pure water pool. Choose a level at most 50.
  Floors at or above that level block the flood. A lower target cannot remove water.
- **Drain Area** removes all connected finite liquid on this deck, including chemicals and fuel.
  It leaves ocean tiles intact. Close the inlet first to prevent a refill.
- Both tools follow open horizontal air paths. They refuse a region over 512 tiles or a partial pool
  before any change. After a door closes, wait for the pool to split.
- The **Burst Water Main** event supplies 50 u/s for up to five minutes at an exposed maintenance pipe.
  Use a wrench on the cyan pipe, then a welder. The gas network stays intact.
- **Ocean Hull Breach** replaces one wall with plating. The wall must separate a lower station room
  from a simulated ocean. Seal the gap to stop the flow. The event cancels if no wall qualifies.
  Beach terrain alone supplies no water. The z trait `Liquid Ocean Level` sets the ocean surface.
  The default is 60. Zero is a valid level.
- Both events require an admin trigger. Neither enters the random event pool.

#### Simulation

`SSliquids` updates active tiles and changed edges. A stable pool shares its surface and mixture
across floor heights. It needs no per-tile flow pass at rest. Use `get_volume()`, `get_depth()`
and `get_head(tile)` for local values. Use `get_reagent_amounts()` for an independent sample.

Each step records volumes before it reserves space. All outlets of a pool share that capacity.
A transfer moves volume, composition, heat and blood color together. A port supplies or removes
liquid at a fixed rate. Only an ocean can sustain pressure above the physical surface.

Air paths control flow. A closed door can divide a pool. Water falls through open space.
A current can move loose items, swimmers and waders. Depth and posture determine head immersion.
The breath code examines internals before it applies oxygen loss.

A surface fire consumes the local fuel share and heats the air on that tile. SSair distributes the
heat through its usual groups. Electrical contacts use the connected liquid and the nearest live source.
A breaker can trip in an empty room. A mob has a three-second interval between shocks.

### TG Proc/File Changes

- Turf and shuttle replacement preserve liquid ownership and release old signals.
- Atmosphere pipelines and heat exchange pipes use the liquid heat and volume accessors.
- Food reactions and reagent containers use the local share of a pool.
- Carbon respiration, species handling and the swim element use head immersion and water contact.
- `code/modules/unit_tests/_unit_tests.dm` includes the water tests in `~nova/liquid_*.dm`.

### Modular Overrides

The liquid subsystem, pools, transfers, currents, windows, refraction, events and hazards live in
`code/liquid_systems/`. The module also supplies drains, ocean turfs, spawners, admin verbs and reagent hooks.

### Defines

See `code/__DEFINES/~nova_defines/liquids.dm` for the depth thresholds, step limits, flow rates,
heat constants and ocean trait. The mob definitions include the SHOCK_NO_CHAIN flag for hazards that select each target directly.

### Included files that are not contained in this module

The TGUI toggle lives in
`tgui/packages/tgui/interfaces/PreferencesMenu/preferences/features/game_preferences/aphelion/water_refraction.tsx`.
