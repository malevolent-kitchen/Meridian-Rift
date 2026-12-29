# Vinde

A door displaces nearby paper, and gusts and rising columns carry loose debris. Dream Seeker animates the motion between server decisions. The existing air connections decide where wind can travel.

## Trying the parts separately

1. Place `/obj/effect/spawner/random/trash/litter` one tile beyond a closed airlock. Open it from the opposite side. The spawner rolls three decals. Try a separate `/obj/effect/decal/cleanable/litter` for a guaranteed paper pile. Watch a sheet break away, then mop up the two pieces separately.
2. Place regular `/obj/structure/flora/tree/pine` trees outdoors in air. Compare their needles against the roots while the breeze moves the crowns. Grass and bushes respond to passing drafts.
3. Put loose papers around an open center tile. Spawn `/obj/effect/temp_visual/wind_vortex/column` on the center. It holds the papers aloft for four seconds, then lets them fall.
4. Place `/obj/effect/realistic_fog` on a draft path. The `dense` and `dense/strong` variants increase opacity. Try an open yard, then a wall with a gap to one side. Send a gust through each anchor and compare the deflection.
5. Put `/obj/effect/decal/cleanable/dirt/dust` or `/obj/effect/decal/cleanable/rubble` on the source tile and compare successive gusts. Clean the tile between casts to see the original palette return.

The garbage spawner can roll litter. Fog, breeze markers, columns and rifts are opt-in.

### Trying a pressure release

Use a single airlock between two rooms with clear floor on both sides. Put scraps on the high-pressure approach and in a row of three across the first tile of the low-pressure room. The middle scrap should line up with the door. Leave room for the others to curl outwards.

1. Try equal pressure first. The door gives the center line a short puff in the direction of approach.
2. Reset the scraps and try a 5 kPa difference, then 20 kPa. Open the door from the low-pressure side. The center scrap moves away from the opening. The two beside it turn in towards the jet, roll forward and peel away in opposite directions. Follow their shadows to separate their path along the floor from their height.
3. Swap the pressure difference and mirror the arrangement. Block one side of the outlet to suppress just that eddy. A closed second airlock in the path also shields sheets beyond it.

## Looking through a rift

`/obj/effect/portal/wind_rift` is a pair of portals that show their exits. The Christmas Planet entrance is the one in the game. For a temporary pair, use two valid teleport destinations and the existing portal helper. Move a paper around the far end, then walk into the near end to arrive on the tile shown at its center. The traveler sees an expanding ring on arrival. Deleting either end closes both.

```dm
create_portal_pair(entrance, destination, 30 SECONDS, newtype = /obj/effect/portal/wind_rift)
```

Call `rift.change_width(TRUE)` to narrow a mouth to a crack and `rift.change_width(FALSE)` to reopen it. Each change takes 0.85 seconds. Travel waits until both ends are fully open. The rift never moves gas or loose objects by itself.

Both the crack and open rim use grayscale sprites. Set `light_color` on a subtype to tint them with their light. The default is green (`#62ff98`). The copied scene keeps the original sprite colors.

The view and travel share `get_link_target_turf()`. Ordinary teleport restrictions still apply. The rift shows a 3×3 scene centered on that turf, on the same level or a different one. It samples the exit up to five times per second while clients are nearby. The rim animates independently. The exit stays centered as you walk past.

Open space uses [z holders](../../../code/datums/elements/turf_transparency.dm) to show turfs on a lower plane. Here the planes can coincide. Putting raw turfs into [vis_contents](https://ref.dm-lang.org/atom/var/vis_contents) would also expose remote click targets. The rift holds a local copy of the visible scene, sorts it by plane and layer, and draws it with [BLEND_INSET_OVERLAY](https://ref.dm-lang.org/atom/var/blend_mode) inside an animated silhouette. It skips portals, invisible and camera-hidden atoms, remote lighting and HUD layers. It cannot reproduce client-only effects or interpolate movement between samples. Ordinary portals are unchanged.

The opening, three traveling contours, 49 rising sparks, glints, ground glow and 27 air streaks come from the prototype's drawing functions. The mask, tinted edge and white highlights change state on the same tick. The 63-frame loops run at 20 fps. The 17-frame transitions gate travel until both seams are fully open.

## Calling the effects

These lower-level effects are also available for doors and tile-based environmental events. The caller picks the origin, direction and timing.

```dm
// One straight draft. Reach is measured in tiles, with one tile of suction behind.
center.blow_draft(EAST, 4, 1)

// A widening gust toward another tile. It carries loose sheets up to seven tiles.
center.cast_gust(aim)

// One four-second column. It holds sheets within one connected tile aloft.
new /obj/effect/temp_visual/wind_vortex/column(center)

// A single visual burst with no displacement.
new /obj/effect/temp_visual/wind_dust(center, EAST)
```

### Moving air outdoors

Place `/obj/effect/abstract/wind_breeze` at the end of an outdoor strip. Its facing sets the prevailing direction. The first gust starts after 1–3 seconds. Another front starts every 2.8–3.2 seconds, with two or three gentle passes between gusts. Each gust has a 35% chance to start from the opposite end and a separate 35% chance to lift loose paper into the next tile.

The front crosses up to seven rows, five tiles wide, one row per 0.4 seconds in a lull or 0.2 seconds during a gust. Each lane stops at a closed air connection, an indoor tile or pressure at or below 5 kPa. The marker checks its own strip. Gentle passes only stir foliage, mist and surface debris.

Each row can lift a cluster of leaves, ash, snow, stone chips or dust. A plume can also lift the material under its anchor. These small client animations stay inside one tile, with at most one cluster per tile. They leave the deposit intact.

### Listening to the wind

A one-tile passage whistles when the sides are sealed and the outlet is open. Doors need at least 2 kPa of pressure difference for a wind cue. Strength changes the clip, loudness or pitch.

The **Ambience** volume setting controls these sounds. A listener needs a direct air path and the source needs more than 10 kPa. A closing door blocks the next cue. A clip that has already started can finish. Breezes share a 2.3-second cooldown per listener. Pressure releases and casts share a separate 1.4-second cooldown.

A gust can take over a sheet without the old column reclaiming it. On release the sheets keep their motion, height and spin.

## What moves

- Doors sample pressure along open, opposing connections after the opening updates the air path. The largest difference above 0.1 kPa determines the direction. Otherwise the opener's approach breaks the tie. A difference below 2 kPa gives a short puff.
- At a pressure drop of at least 2 kPa and below 25 kPa, a pulse picks up loose objects one tile upstream, on the threshold and up to four tiles downstream. The front advances one tile every 0.1 seconds. Launch speed increases with the square root of the pressure drop and falls off with distance. The two tiles flanking the outlet can form short counter-rotating eddies. Their paths are an animation model. LINDA handles all gas exchange across the door.
- At 25 kPa and above, the opening hands displacement to spacewind. LINDA still checks resistance, force, vetoes and the current air cycle. A successful horizontal push sends eligible paper into flight. Anchored litter responds through the existing resisted-spacewind signal. Other objects take the ordinary step. Pressure releases can raise a plume even without paper.
- Loose papers, newspapers, selected empty snack wrappers, newsprint and cardboard respond. Each of the six paper pile sprites separates once along a visible sheet edge. The original decal keeps the rest and one new decal carries the sheet. Both pieces remain cleanable throughout the flight. A strong draft can also move cardboard.
- A single gust raises a 1.2-second dust plume with a few live grains. Adjacent piles share its wake. It disappears automatically.

## Rendering

### Paper and dust

Doors, spacewind, breezes, gusts and columns share `/datum/component/wind_flight`. A door pulse has its own clock, so it can affect a flying sheet without restarting a cast. Each delayed pulse checks the air path again before lifting a sheet or separating a pile. The eddies fade in under a second and the sheet coasts to a stop.

The solver advances in 1/120-second steps. Each tile crossing checks air connectivity and normal movement. A pickup or other external move ends the flight. The shadow fades with height. Landing removes the component and leaves the same cleanable scrap at its final offset. Settled scraps have no processing loop.

### Dense piles

Up to 17 pieces of each kind fly independently. Above that threshold, up to ten pieces in the same quarter of a tile can share a path and shadow. The heavier bases and lighter sheets travel separately. Pickable papers, newsprint and cardboard keep individual flights.

The leading decal carries the others while they fly. Each piece keeps its original cutout and returns to the floor as a separate cleanable when the group lands. Removing a piece also removes its visual. Teleporting the leader drops the other pieces on the tile it left.

### Viewing distance and simultaneous gusts

Each 200 ms batch advances all 24 physical steps. Nearby decals and all pickable items get four interpolated poses. A decal gets two farther out and one when distant or unwatched. Approaching within twelve tiles restores two poses and within four restores all four. Moving away takes six and fifteen tiles respectively to drop a level. Each change preserves the endpoint, shadow, spin and momentum.

The closest client eye on the same level sets the shared detail. Camera positions are sampled once per active tick and distances once per occupied tile. A nearby camera behind a wall can raise detail for other viewers. Sight, lighting and invisibility still belong to BYOND. There are no client-specific image copies. A rift continues to sample the remote appearance at the batch endpoint.

Simultaneous calls to `cast_gust()` are staggered across up to four ticks. A burst of twelve starts three per tick. Sound, animation and pickup start together, after a fresh air-path check. At the usual 20 server ticks per second the last group is scheduled 150 ms later. Scheduling pressure can add more delay. Direct `launch_wind()` calls remain immediate.

### Shadows and gusts

The shadow is attached to the paper's `vis_contents`. It inherits translation, ignores the folding transform and subtracts the flight height to stay on the floor. This keeps shadows out of collision checks on crowded tiles.

The gust alternates edge-on and broadside poses, then lets the paper skid to rest. [Falling-plate experiments](https://ecommons.cornell.edu/entities/publication/06483654-e7b8-4900-8922-42bc3b6c7bfa) informed the combination of flutter and tumble. In a column each sheet rocks about its own resting height, then coasts as the column subsides. Height and rotation vary with the material.

`icons/wind.dmi` contains 24 gust frames at 20 fps. The visual extends beyond the center tile and can overlap scenery. Only the physical debris checks walls.

A plume samples its turf once. Rubble has a cool stone tint. Other tracked deposits use the dirt system's underfoot material and film color. Bare soil uses the mud palette, sand uses dust, volcanic ash uses ash and snow has an icy blue tint. These apply a 90% desaturation before tinting the sprite, preserving opacity and a little warmth in the highlights. Unmarked station floors keep the original artwork. The effect leaves the underlying material in place.

### Foliage

The pines use one continuous horizontal shear with the pivot a tenth of the sprite height above the bottom. Each tree has its own amplitude, delay and period. The horizontal offset is linear in height and the vertical coordinate is unchanged. Sine easing slows the crown near each turnaround.

Meridian sets `PIXEL_SCALE` on movable objects by default. The wind clears it on participating plants to use [bilinear sampling](https://ref.dm-lang.org/atom/var/appearance_flags). This softens fractional edges and avoids a row of needles snapping to the next pixel at once. [Linear matrix interpolation](https://ref.dm-lang.org/proc/animate) keeps the pivot still. Only the outdoor pine breeze loops while idle.

### Crimson Grid fog

[DarkPack's weather effect](https://github.com/Monkestation/crimson-grid/blob/476026f63d97ac788ecca69fc042f97da2353057/modular_darkpack/modules/weather/code/effects.dm) drifts a single 256×256 texture up to three tiles in each direction, then returns. Each leg lasts 10–20 seconds. The three alpha ranges are 5–21, 10–40 and 20–80. Fog is decorative and click-through. It does not change gas composition or line of sight.

Each patch lives on the game plane at a fixed tile. Panning the camera translates the patch and the ground by the same amount. Its apparent depth comes from overlapping textures with independent drift, scale, rotation and opacity. By default, walls, windows and even open doors limit its reach at placement. Replacing a patch recalculates that footprint after construction. Gusts sample the surface tint and current air connections, turning along a wall or stopping at a dead end.

The three patches in the Lost Property cave use DarkPack's full-size drift behind the rock edges and the chute. They still use local clearance for gusts.

The port combines scale and rotation in one matrix, preserves mapped offsets and adds a brief displacement when wind touches the anchor.

## Integration

The hooks are in `code/game/machinery/doors/door.dm`, `code/game/machinery/doors/airlock.dm`, `code/modules/atmospherics/environmental/LINDA_turf_tile.dm` and `code/game/objects/effects/spawners/random/trash.dm`. The cleanable initializer in `code/game/objects/effects/decals/cleanable.dm` skips the merge scan for nonmerging decals and beauty tracking for neutral ones. The focused tests are in `code/modules/unit_tests/~nova/vinde.dm`.

## Credits

The six wind cues, animated surface debris and the 20 fps Updraft loop in `channels.dmi` are original to Vinde.

The shadow in `icons/kinetic.dmi` is original to Vinde.

The [trash sheet](https://github.com/Monkestation/crimson-grid/blob/476026f63d97ac788ecca69fc042f97da2353057/modular_darkpack/modules/decor/icons/trash.dmi) and [fog sheet](https://github.com/Monkestation/crimson-grid/blob/476026f63d97ac788ecca69fc042f97da2353057/modular_darkpack/modules/weather/icons/fog.dmi) contain selected states from Crimson Grid / DarkPack at `476026f63d97` under [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/). Unused states were removed. The original import does not identify individual artists for the paper and fog. Later trash art is credited to INFRARED_BARON in [Mapping DLC 2026](https://github.com/Monkestation/crimson-grid/commit/394cfef1af8).

Fog adapts [FalloutFalcon's weather implementation](https://github.com/Monkestation/crimson-grid/commit/27a39641284) under [AGPL v3](https://www.gnu.org/licenses/agpl-3.0.html). The [DarkPack litter definitions](https://github.com/Monkestation/crimson-grid/blob/476026f63d97ac788ecca69fc042f97da2353057/modular_darkpack/modules/decor/code/trash.dm) and outdoor sway inspired the effect. Meridian provides the foliage.
