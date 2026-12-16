# Sewer junction

The water effects work on any map. A spill, an open valve or a rising pool on a normal floor uses the same renderer. The template and cabinet let you repeat the three demo scenarios.

## Run the scene in game

1. Start a round on a local test server. As a debug admin, observe an empty area and choose **Debug → Map Template - Place → sewer_junction.dmm**. Center the [27 × 15 template](../../../_maps/templates/sewer_junction.dmm) on your ghost. Check the green preview before confirming. Placement replaces those tiles. No station map loads this room by default.
2. Use **Game → Change View Range** and enter `13` to see the full width. Enable **Gameplay → Deep water refraction** for distortion on submerged floors. It defaults to off.
3. Wait for the channel to fill. Click **sewer junction controls**, the electrical cabinet on the north wall, two tiles west and five north of center. A debug observer can use it from the middle of the room. A character can use it from an adjacent tile.
4. Try **Doors** first. Watch the east bay take water through the closed grate. About 30 seconds in, the west door swings open and the dry bay floods.

| Setting | What happens |
| --- | --- |
| Doors | Start with water level at the walkway. Two floor grates feed 100 u/s each for 31 liquid steps. The solid door starts opening after step 30. |
| Valves | Start at normal depth, run the west inlet and east outlet for 365 steps, then let the current settle. |
| Fill | Start dry and feed the west inlet for 725 steps. Watch the front spread along the bed and rise onto the walks. |
| Stop | Close only the valves the running cycle opened. The pool keeps moving. |
| Dry, Normal, Flood, Deep | Reset to an empty channel or a surface at −8, +9 or +30 respectively. These settings leave the valves closed. |

Starting a setting other than **Stop** turns off the pump, shuts the valves, drains the room and closes the doors before setting the starting level. The pump keeps its tank contents. Clear both thresholds first. The controls refuse to reset a breached room or remove mixed liquids. Changing a running cycle's wheel by hand ends the cycle on the next liquid step.

The cabinet uses the same [liquid subsystem](../../../modular/modules/liquids/module.md), valves and doors as manual play. The game advances about one step per second. Movement, obstructions and changes to the room can alter the result. For comparison with the browser preview, select **1×** and **Game layers**. This view samples the game sprites. Lighting, blending and frame timing are estimates.

## Try the water

The channel fills once, after air paths are ready. Its starting surface is at −8. The lowered floor holds ordinary water from the existing liquid subsystem. Draining exposes the silt underneath.

| Location | Height | Starting water per tile | Flood at +9 |
| --- | ---: | ---: | ---: |
| Walkway | 0 | Dry | 90 u, ankle |
| Ledge | −16 | 80 u, ankle | 250 u, waist |
| Bed | −30 | 220 u, waist | 390 u, submerged |

Coordinates count from the southwest corner, starting at (1, 1).

- Click the copper west wheel at (3, 9) to supply up to 100 u/s. Click the blue east wheel at (25, 9) to remove up to 100 u/s. Click again to stop. The light shows whether the valve is open. The jet and intake eddy show water actually moving. A blocked inlet or dry outlet can be open and still.
- Click the pump at (14, 3) to siphon into its 10,000 u tank. Alt-click reverses flow. Examine it for the current direction and tank contents. The housing uses the source generator art.
- The cabinet is at (12, 13). The two bay feeds at (6, 5) and (22, 5) can also be opened individually. Choose **Flood** to raise the water over the walk. Water passes through the east grate at (22, 4) and fills the east bay. The closed grate still blocks people. Open the solid west door at (6, 4) to let water rush into the dry bay.

The room has 52 bed tiles and 55 ledges. At startup they hold 15,840 u in one pool. The crossing uses grating and guardrails over the bed. The grate does not split the pool. Plain pipe runs, other drain covers, the fusebox, sprinklers, tanks, the burn barrel and access props are scenery. Manholes and ladders have no destination in the template.

### Watch the current

Both valves start closed. Open both wheels to drive water from west to east. Watch the ripples where the stream splits around the west bank and turns toward the pump. The drain can take only what reaches it, so the west walk can flood while the east walk is still dry. Close the wheels to watch the current settle. Turn on **Gameplay → Deep water refraction** to see the submerged floor distort.

For a waterline comparison, use **Flood Here to Level** on the bed at `9`, `19`, `29` and `39`. Watch the barrels, pallet stack and bags along the north wall. Their bases share a waterline measured from the tile floor. The loose pallet and scattered litter lie flat under the water. The tops of tall machines can remain visible above a fully submerged tile.

The shared [water sprites](../../../modular/modules/liquids/icons/obj/effects/water_motion.dmi) supply animated shores, ripples, slow and fast wave crests in eight directions, and waterlines from 1 through 32 pixels. Place ordinary wall fixtures facing the channel to see reflections. Turn a lamp off and its reflection will disappear.

Open the west door against a flooded channel to see the spray. A newly wetted floor throws a few droplets. A faster rise can throw a larger splash over shallow water. Sudden large changes in height keep the normal liquid splash. The [valve animations](effects/valves.dmi) build on the original `piping33` and `piping36` artwork.

## Map survey

The sample is a new junction based on three maps in Crimson Grid's `_maps/map_files/Vampire/`. Counts cover tiles with the exact area `/area/vtm/interior/sewer`. Named subareas such as the bar and warren were checked separately for details and equipment. Pipe counts include multiple pieces on one tile.

| Map | Example stretch on z1 | Sewer tiles | Pipe pieces | Canal and tile walks | Bed and ledge |
| --- | --- | ---: | ---: | ---: | ---: |
| `san_fangsisco/sanfangsisco.dmm` | x3–38, y118–136 | 14,180 | 2,830 | 3,875 | 2,956 |
| `oakland/bomby_oakland.dmm` | x3–38, y164–182 | 10,030 | 2,481 | 3,359 | 2,208 |
| `westfield_mall/westfield_mall.dmm` | x3–38, y41–59 | 14,509 | 24 | 513 | 693 |

San Fangsisco runs the upper double pipe 32 pixels above the walk. Oakland supplies the grating, rail and valve references. Westfield has long stretches of bare rock. The most common walls are rock (13,595 tiles) and old brick (6,348). The three areas use 21 pipe states. The kit includes the entire pipe sheet.

## Mapper's sprite list

See [doors and dressing](dressing.md) for the door, decal, prop, fence, rock, access and low-wall variants. Paths here are relative to this module's `icons/`. The kit contains 56 DMI sheets with 1,711 source states and 27 additional door states assembled from the original frames. Blank states on the original pipe and legacy wall sheets are included in the count.

| Sheet | States and placement |
| --- | --- |
| `pipes.dmi` | `piping1`–`piping43` on `/obj/structure/sewer_pipe`. Use `piping1` with `pixel_y = 32` over the walk, `piping31` below, `32` and `35` up the sides, and `38`, `40`, `41`, `43` for turns. Use `/valve` and `/valve/outlet` on channel tiles for working wheels. |
| `floors.dmi` | Under `/turf/open/floor/plating/sewer`, the base uses `canal1`–`3`, `/tiles` uses `canal_plating1`–`4` and `/lining` uses `canal_concrete`. The `/channel` and `/channel/ledge` states retain their source names `shit` and `shit_border`. |
| `floors.dmi` | `/channel/stained` and `/channel/stained/red` use `acid` and `blood` as cosmetic bed art. The liquid mixture controls hazards. `/grate` and `/grate/dirty` use `lattice_new` and `lattice_new_dirt`. `/obj/structure/lattice/sewer` uses `lattice_grate`. |
| `floors.dmi` | Other floors include `concrete1–4`, `cave1–7`, `stone1–8`, `rough`, `dirt`, `dirt_alt`, `dirt_rails`, `sidewalk1–3`, `sidewalk_poor1–3`, `sidewalk_old1–4`, `wood1–12`, `woodd1–12`, `wood_smooth_old`, `toilet1–9`, `bacotell1–4` and `circle_large`. See [channel.dm](code/channel.dm) for paths. |
| `edges.dmi` | `/obj/effect/turf_decal/sewer` has `border`, `border_inverse`, `border_corner`, `border_corner_inverse`, `border_end`, `stock` (gutter) and `support`. The `/flesh` decal uses `tzimisce_floor` from the floor sheet. |
| `walls/<finish>/{wall,frill}.dmi` | `/turf/closed/wall/sewer` uses `brick_old`. Other finishes are `rock`, `junk`, `junk_alt` (path `/junk/alt`), `rustbad`, `brick`, `metal`, `bar`, `rich_old`, `market`, `default` and `painted`. The upper face follows the wall junction. Legacy `default` uses cardinal connections. |
| `railings.dmi` | `/obj/structure/railing/sewer` uses `railings_sewer`. The `/industrial` and `/metal` styles use the `indus_` and `civ_` sets, with `full`, `solo`, `end` and `end_b` variants. |
| `machinery.dmi`, `sprinkler.dmi` | `/obj/structure/liquid_pump/sewer` uses `gen_off` and `gen`. Under `/obj/structure/fluff/sewer` the `/transformer`, `/fusebox` and `/sprinkler` props use `sstation`, `fusebox` and `sprinkler`. The sheets also contain the off and spray states. |
| `tank.dmi`, `tank_large.dmi`, `fire_barrel.dmi` | `/tank`, `/tank/horizontal` and `/fire_barrel` use `largetank_pipe`, `big_tank` and `fire_barrel`. These sheets include the chemical tank, broken container, damaged tank, burning barrel and grill variants. |
| `areas.dmi`, `fog.dmi` | `/area/misc/sewer` uses `sewer`. Place `/obj/effect/sewer_mist` sparingly. A single `fog` sprite covers an 8 × 8 space. |

Use existing Meridian lights, catwalks, lattice, standard railings and siding where the art is shared. The import covers the sewer environment. It leaves unrelated residential and shop furnishings, NPCs, faction locks, quests and source map scripts in Crimson Grid.

## Art provenance

Art from [Monkestation/crimson-grid at 476026f](https://github.com/Monkestation/crimson-grid/tree/476026f63d97ac788ecca69fc042f97da2353057), derived from DarkPack13 / SecondCity. Credit to the original contributors. The [source README](https://github.com/Monkestation/crimson-grid/blob/476026f63d97ac788ecca69fc042f97da2353057/README.md#license) specifies [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/) for art unless otherwise indicated. The adapted sprite sheets retain that license.

- Source paths under `modular_darkpack/modules/` include `walls/icons/floors.dmi`, `decor/icons/{pipes,decals,railings,fires}.dmi`, `weather/icons/fog.dmi`, `areas/icons/areas.dmi`, `electricity/icons/electricity.dmi`, `fire/icons/sprinkler.dmi` and `deprecated/icons/{tank,tank_large}.dmi`.
- Wall sources are `icons/obj/smooth_structures/darkpack/wall/<finish>/`. The rock base and default pair come from `modular_darkpack/modules/walls/icons/{rock_wall,walls,wallfrills}.dmi`. The 21 cutter PNGs are unchanged. Local TOMLs use Meridian's diagonal template with equivalent cut positions.
- The port selects relevant states and adds door aliases and transitions. Source directions, frame pixels and animation timings are preserved. The test room, valve behavior and mapper types are new for Meridian.
