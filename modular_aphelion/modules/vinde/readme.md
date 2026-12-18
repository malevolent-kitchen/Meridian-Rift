# Vinde

A door displaces nearby paper, a powered fan pumps gas and a short whirlwind circulates loose debris. Dream Seeker animates the motion between server decisions. The fan pumps while running. By default a paired rift transfers one small packet of gas each time it opens. The other sources use the existing air connections to decide where wind can travel.

## Open the wind laboratory

In an initialized local round, open **Debug → Advanced ProcCall**. Choose **No** for “Proc owned by something?”, enter `/proc/load_wind_lab` and accept **0** arguments. Follow the coordinate link in chat to the central crossroads. Calling it again returns the same turf.

The [29 × 21 laboratory](../../../_maps/templates/lazy_templates/wind_lab.dmm) occupies a reserved block, isolated from the station. It only loads on request and stays available for the round.

| From the crossroads | Exercise |
| --- | --- |
| Northwest | Close both glass doors and press **Recharge pressure chamber**. Open the partition to release a 20 kPa pressure difference through 21 scraps. Compare the jet with the two curling edges. The control refuses to refill an open chamber. |
| Southwest | Click the fan to start it. Watch the sheets divide between two arms and rejoin at the far end. Alt-click to reverse it. Use **North Damper** to isolate the north arm, then reload the outlet. |
| Northeast | Watch the crowns, leaves and mist as each breeze crosses the garden. Ctrl-click **Start wind tunnel** to send a gust west across the ash, stone chips, dust and snow. A normal click launches a tornado. Watch the dust change color and the released scraps coast past the funnel. |
| Southeast | Pick up the focus or primer and try the six wind actions on the same pile. Alt-click the rift to close and reopen it, then walk through to the garden. Ctrl-click the reload button to try a [rift current](#rift-currents). |

Alt-click a reload control to concentrate 100 scraps in front of its wind source. The garden control also starts the tornado. After five seconds, a normal press restores the usual spread of 17 scraps, or 21 in the pressure chamber. Each control replaces only its own scraps. The garden's Ctrl-click shares that cooldown and leaves the stock intact. The door, shutter, fan and rift use their ordinary in-game interactions.

## Trying the parts separately

1. Place `/obj/effect/spawner/random/trash/litter` one tile beyond a closed airlock. Open it from the opposite side. The spawner rolls three decals. Try a separate `/obj/effect/decal/cleanable/litter` for a guaranteed paper pile. Watch a sheet break away, then mop up the two pieces separately.
2. Put `/obj/machinery/ventilation_fan` in a powered passage with air on both sides. The machine faces its exhaust. Click to switch it on or off and Alt-click to reverse it. Try a one-tile-wide corridor that turns a corner two tiles past the fan. Fit an airlock just around the bend and leave paper beyond it. Open the door and watch the current reach the paper on the next fan cycle.
3. Place regular `/obj/structure/flora/tree/pine` trees outdoors in air. Compare their needles against the roots while the breeze moves the crowns. Grass and bushes respond to passing drafts.
4. Put loose papers around an open center tile. Spawn `/obj/effect/temp_visual/wind_vortex` on the center. The column lasts four seconds. Try `/obj/effect/temp_visual/wind_vortex/tornado` for a moving funnel. Point it down a clear lane with the map editor's direction control.
5. Place `/obj/effect/realistic_fog` on a draft path. The `dense`, `dense/strong` and `dense/extreme` variants increase opacity. Try an open yard, then a wall with a gap to one side. Send a gust through each anchor and compare the deflection.
6. Put `/obj/effect/decal/cleanable/dirt/dust` or `/obj/effect/decal/cleanable/rubble` on the source tile and compare successive vortices. Clean the tile between casts to see the original palette return.

The garbage spawner can roll litter. Fans, fog, breeze markers, vortices, rifts, the wind focus and the rift primer are opt-in.

### Trying a pressure release

Use a single airlock between two rooms with clear floor on both sides. Put scraps on the high-pressure approach and in a row of three across the first tile of the low-pressure room. The middle scrap should line up with the door. Leave room for the others to curl outwards.

1. Try equal pressure first. The door gives the center line a short puff in the direction of approach.
2. Reset the scraps and try a 5 kPa difference, then 20 kPa. Open the door from the low-pressure side. The center scrap moves away from the opening. The two beside it turn in towards the jet, roll forward and peel away in opposite directions. Follow their shadows to separate their path along the floor from their height.
3. Swap the pressure difference and mirror the arrangement. Block one side of the outlet to suppress just that eddy. A closed second airlock in the path also shields sheets beyond it.

### Trying a junction

Build a one-tile-wide T with the fan blowing east into the stem. Put the junction two tiles past the fan and leave air behind the fan. Fit an airlock one tile north of the junction. Leave the south arm open.

1. Open the airlock and put a handful of `/obj/effect/decal/cleanable/litter/scrap` on the tile between the fan and the junction. Switch on the fan. Watch the shadows to see the split.
2. Alt-click the fan while the sheets are in the two arms. Suction gathers them back toward the grille.
3. Close the north airlock and reverse the fan again. The open south arm now gets the full jet. Switch off the fan to let the scraps coast and settle.

## Trying the kineticist and the warlock

Take the primer from the southeast chamber or spawn `/obj/item/rift_primer`. Use the book in hand to change lessons. Select an action and click its target. The wind lesson starts open. Other lessons reach five visible tiles. The book grants actions only while held. Switching lessons preserves the time left on each cooldown.

Along the chamber’s north wall, look for the empty beaker, wind focus, primer, charged cell, loose empty cell, sandstone and water tank, in that order from west to east. Leave the empty cell on the floor for Bridge or Guide. For Water, hold the primer and beaker, then aim at the tank before aiming at the clear runway. These supplies are confined to the optional laboratory.

| Kinetic discipline | Technique | Try it in the station |
| --- | --- | --- |
| Wind | Draw, Gust, Vortex, Wind Wall, Updraft, Tempest | Use the loose scraps and the paired rift in the exercise below. |
| Electricity | Bridge | Hold a charged cell and target a loose cell on the floor across open air. A branching arc transfers up to 200 J, limited by the available charge and free capacity. Both cells must be finite. |
| Fire | Carry Heat | Aim at a different tile connected by open air. The jet moves up to 10 kJ from your tile and leaves a brief flare. It stops at 0 °C at the source or 80 °C at the destination, without lighting a fire. |
| Water | Gather Water, Rime | Hold an open cup or beaker in your other hand. Use Gather Water on a water tank or open cup on the ground, then aim Rime at a floor to freeze five units into a twelve-second slick. |
| Earth | Rampart | Hold sandstone and aim at a clear floor. A short tremor raises one brick into a barrier for 12 seconds. Air can pass through it. Movement resumes when the rubble clears. |
| Telekinesis | Guide | Stand still and click a visible, loose small item. It glides up to three steps toward you. A closed route, pickup, page change or dropping the primer releases it. |

A warlock opens a patron’s page. Each patron grants two favors per primer. Switching pages or giving the book away preserves those balances. A successful invocation spends one favor. Examine the primer to see the current terms. Hold it and Alt-click the book next to a `/obj/effect/portal/wind_rift` to offer the toll and refill that patron’s favors.

| Patron | Invocation | Toll |
| --- | --- | --- |
| The Ferryman | Passage moves you to a visible clear floor, subject to teleport restrictions. | Five units of water in a held open cup |
| The Hollow Choir | Refrain draws loose sheets together. A reverse vortex answers 0.65 seconds later. | One cleanable paper scrap underfoot |
| The Cinder Saint | Reprieve extinguishes a person who is on fire. | Three degrees of local air temperature, down to freezing |

Gather Water draws up to ten units through a clear air path. The source must hold plain water and the receiving cup must be empty or contain only water. The cup takes only what fits. You can also cast Rime directly from a cup you filled by hand.

Fire and water streams stretch along the path while keeping their width. Gather Water flows back to the reader. Rime flows outward and crystals spread across the destination floor. These effects play once over 48 frames at 20 fps. Bridge uses a shorter 28-frame pulse with a glint at the receiving cell. Guide shortens its tether with each glide. Rampart holds a still pose between the rising stone and the final 18 frames of falling debris.

## Recreating The Crossing

1. Choose an open room with at least seven tiles of space to the east. Spawn `/obj/effect/spawner/wind_scraps` two tiles east of where the rift will appear. It scatters 17 cleanable scraps over the same footprint as the prototype. A single sheet uses `/obj/effect/decal/cleanable/litter/scrap`.
2. Put a pair of rifts on open floors as described below. Each seam widens over 0.85 seconds. At 0.42 seconds nearby paper lifts and tumbles. The intake pulls east-side material toward its opening. The exhaust blows east. Examine a rift for its direction and the rotating study marks. Alt-click it to narrow or reopen both ends.
3. Pick up `/obj/item/wind_focus`. Select an action and click a visible turf within seven tiles. Use **Draw** to gather the scraps. Aim **Gust** past them to send a front through the pile. Center **Vortex** a little ahead of the pile to watch the scraps orbit, rise and settle. Recast while the paper is aloft to change its path. Close a door between the source and target to test the air path.
4. Try **Vortex** over the outlet of a switched-off fan. Turn it on as the sheets lift. A strong jet can strip sheets out of the orbit and carry them through an open door. Watch their shadows spread across the passage as they bank around the bend. Reverse the fan while they are aloft to draw them back toward the grille.
5. Stand next to a rift to use its current. An open seam strengthens Gust. The intake reverses the vortex and gives the streaks a warmer tint. Away from a rift, the caster supplies the current. Plumes pick up the local surface color in either case.

### Maintaining a current

Hold either the wind focus or the primer on its Wind page. Select an action and click a visible open tile within seven tiles. The action stays selected while the current runs. Click its button again to release it early. Changing actions, dropping the device, changing lessons or losing the ability to act also releases it. A newly closed air path between you and the current interrupts it. The sheets coast and fall from their current height.

| Action | Try it in the laboratory | Cooldown after release |
| --- | --- | --- |
| Wind Wall | Stand south of a row of paper and aim north at the middle. A five-tile strip carries sheets east, to your right. Aim from the opposite side to reverse it. Close a side door to cut the strip short. | 2 seconds |
| Updraft | Aim at the middle of a pile. The center and eight neighboring tiles hold loose objects aloft at different heights. Release them or use Draw to gather them. | 2 seconds |
| Tempest | Aim down a passage. The eye advances one tile every 0.4 seconds. Click a second tile to steer. The eye waits at each waypoint, taking up to eight steps in all. A closed edge ends the run. | 4 seconds |

Wind Wall and Updraft last four seconds. Tempest releases its riders after the eighth glide and fades. A second aim changes the route without resetting the clock. A diagonal aim for Wind Wall uses the dominant axis, with the north–south axis winning a tie. A nearby intake reverses the wall's direction and the funnel's spin. Changing pages in the primer preserves the remaining wind cooldowns.

The six actions live under `/datum/action/cooldown/wind` and can also be granted directly. For an environmental effect, call `source.cast_wind("gust", aim, inward = FALSE, wide = TRUE)` on an open turf. Other supported effects are `"draw"`, `"vortex"`, `"wall"`, `"updraft"`, `"tempest"` and the shorter `"opening"` pulse. The three maintained effects return their temporary object so the caller can end it early. A moving Tempest accepts `storm.steer(aim)`.

## Looking through a rift

Place two `/obj/effect/portal/wind_rift` instances on open tiles and give them the same unique `rift_id` in the map editor. Set `inward = 1` on one end to choose the intake. The laboratory draws air from the garden and exhausts along the longer indoor runway. A lone crack stays passable. A matched pair opens in both directions. Move a paper around the far end, then walk into the near end to arrive on the tile shown at its center. The traveler sees an expanding ring on arrival. Deleting either end closes both. For a temporary pair, use two valid teleport destinations and the existing portal helper.

```dm
create_portal_pair(entrance, destination, 30 SECONDS, newtype = /obj/effect/portal/wind_rift)
```

Both the crack and open rim use grayscale sprites. Set `light_color` on either end in the map editor, or call `rift.set_rift_tint("#ff8833")` at runtime. The default is green (`#62ff98`). The rim and its local light change together. The copied scene keeps the original sprite colors.

The view and travel share `get_link_target_turf()`. Ordinary teleport restrictions still apply. The rift shows a 3×3 scene centered on that turf, on the same level or a different one. It samples the exit up to five times per second while clients are nearby. The rim animates independently. The exit stays centered as you walk past.

Open space uses [z holders](../../../code/datums/elements/turf_transparency.dm) to show turfs on a lower plane. Here the planes can coincide. Putting raw turfs into [vis_contents](https://ref.dm-lang.org/atom/var/vis_contents) would also expose remote click targets. The rift holds a local copy of the visible scene, sorts it by plane and layer, and draws it with [BLEND_INSET_OVERLAY](https://ref.dm-lang.org/atom/var/blend_mode) inside an animated silhouette. It skips portals, invisible and camera-hidden atoms, remote lighting and HUD layers. It cannot reproduce client-only effects or interpolate movement between samples. Ordinary portals are unchanged.

The opening, three traveling contours, 49 rising sparks, glints, ground glow and 27 air streaks come from the prototype's drawing functions. The mask, tinted edge and white highlights change state on the same tick. The 63-frame loops run at 20 fps. The 17-frame transitions gate travel until both seams are fully open. A normal opening takes at most 2% of the intake tile's contents, further limited to the fraction corresponding to 2 kPa at the source. Blocking either mouth stops the transfer.

### Rift currents

In the southeast chamber, Ctrl-click **Reload scraps** to cycle through the three experiments below and back to manual control. A normal press still replenishes the runway. Watch the tile immediately east of each mouth. Pale blue streaks move out into the room and warm ones pull toward the garden seam. Alt-click either seam between transitions to take over and change its width.

| Mode | What to watch | Maximum packet |
| --- | --- | --- |
| `leak` | A hairline crack ruffles paper in place every 2.8 seconds. The destination stays visible through the slit. Travel is closed. | 0.1% or 0.1 kPa |
| `unstable` | A gust breaks through as the pair widens. The next closing starts 3.2 seconds after widening begins. A new opening follows 2.2 seconds after closing starts. | 1% or 1 kPa |
| `steady` | The rim stays open. Wind stirs the next two connected tiles once a second. Place a fresh page in the stream to see which way it carries. | 0.4% or 0.4 kPa |

Call `gate.set_rift_mode("steady")` on either linked end to start the same experiment at runtime. After 24 seconds, or on `gate.set_rift_mode("normal")`, both ends return to manual control at their current width. The smaller packet limit applies. Automatic transfers stop at 85% of one atmosphere on the intake side or 2 kPa of opposing pressure. Immutable gas mixtures and blocked mouths cannot exchange air. An ordinary opening still stirs local paper even if the remote mouth is sealed.

To place an environmental effect, set `rift_mode` on either mapped end. If both specify different experiments the exhaust wins. The mapped rhythm and any travel windows persist after the first 24 seconds. Only the visible wisps and surface debris continue then, with no further automatic pumping, item movement or sound.

## Calling the effects

These lower-level effects are also available for doors, vents and tile-based environmental events. The caller picks the origin, direction and timing.

```dm
// One straight gust. Reach is measured in tiles, with one tile of suction behind.
center.blow_draft(EAST, 4, 1)

// One counterclockwise pulse around the ring.
center.swirl_draft(clockwise = FALSE)

// One four-second whirlwind. Pass FALSE as the second argument to reverse it.
new /obj/effect/temp_visual/wind_vortex(center)

// A single visual burst with no displacement.
new /obj/effect/temp_visual/wind_dust(center, EAST)
```

The manual `swirl_draft()` pulse gives the ring one tangential kick. A quarter-turn requires both spokes and both outside edges to pass air. The standalone whirlwind and the Vortex power lift sheets within three connected tiles into the same continuous orbit.

### Moving air outdoors

Place `/obj/effect/abstract/wind_breeze` at the end of an outdoor strip. Its facing sets the prevailing direction. The first gust starts after 1–3 seconds. Another front starts every 2.8–3.2 seconds, with two or three gentle passes between gusts. Each gust has a 35% chance to start from the opposite end and a separate 35% chance to lift loose paper into the next tile.

The front crosses up to seven rows, five tiles wide, one row per 0.4 seconds in a lull or 0.2 seconds during a gust. Each lane stops at a closed air connection, an indoor tile or pressure at or below 5 kPa. The marker checks its own strip. Gentle passes only stir foliage, mist and surface debris.

Each row can lift a cluster of leaves, ash, snow, stone chips or dust. Clean the patches in the garden to see leaves on the next pass over bare grass. A plume can also lift the material under its anchor. These small client animations stay inside one tile, with at most one cluster per tile. They leave the deposit intact.

### Listening to the wind

Compare the pressure chamber with a freestanding door. A one-tile passage whistles when the sides are sealed and the outlet is open. The fan also changes tone when a side opens. Doors need at least 2 kPa of pressure difference for a wind cue. Strength changes the clip, loudness or pitch. Draw pulls inward, Vortex pulses and a tornado carries its sound along with its eye.

The **Ambience** volume setting controls these sounds. A listener needs a direct air path and the source needs more than 10 kPa. A closing door blocks the next cue. A clip that has already started can finish. Fans and weather share a 2.3-second cooldown per listener. Pressure releases and spells share a separate 1.4-second cooldown.

A tornado travels up to eight tiles over 3.2 seconds and collects nearby material as it goes. The moving eye carries its orbit with it. A closed edge cuts the run short. The funnel samples each new surface for its tint and sheds dust along its path. On release the sheets retain their lateral motion, height and spin. A new cast can take over a sheet without the old funnel reclaiming it.

## What moves

- Doors sample pressure along open, opposing connections after the opening updates the air path. The largest difference above 0.1 kPa determines the direction. Otherwise the opener's approach breaks the tie. A difference below 2 kPa gives a short puff.
- At a pressure drop of at least 2 kPa and below 25 kPa, a pulse picks up loose objects one tile upstream, on the threshold and up to four tiles downstream. The front advances one tile every 0.1 seconds. Launch speed increases with the square root of the pressure drop and falls off with distance. The two tiles flanking the outlet can form short counter-rotating eddies. Their paths are an animation model. LINDA handles all gas exchange across the door.
- At 25 kPa and above, the opening hands displacement to spacewind. LINDA still checks resistance, force, vetoes and the current air cycle. A successful horizontal push sends eligible paper into flight. Anchored litter responds through the existing resisted-spacewind signal. Other objects take the ordinary step. Pressure releases can raise a plume even without paper.
- The fan uses the environment power channel. Each atmosphere cycle transfers a bounded packet from intake to outlet. Its maximum pressure rise is 4 kPa, with a full-flow reach of six tiles and three tiles of suction. The `/ducted` installation reaches 16 and eight respectively. Backpressure weakens the draft. Closed ports, power loss and insufficient inlet pressure stop it.
- In open rooms the jet goes straight and stops against a broad flat wall. A side duct off a straight run needs a narrow entrance with walls on both sides. Where the way ahead is blocked, the jet can turn a corner or split between two passages. At a four-way crossing it can feed three exits.
- Each fork divides the incoming flow equally among its exits. Suction follows the same paths toward the fan. A sheet uses its seed to choose an arm and keeps that choice while turning. A grille can pass air while sending the sheet down another open arm. When routes meet, the first shortest path reaches the shared tile. This keeps loops bounded.
- The fan moves gas between its ports once per cycle. The measured flow steers debris downstream. Independent jets add together, so equal opposing fans cancel. Closing a connection immediately cuts the blocked route. The fan traces the available paths again on its next cycle.
- Loose papers, newspapers, selected empty snack wrappers, newsprint, scrap paper and cardboard respond. Each of the six paper pile sprites separates once along a visible sheet edge. The original decal keeps the rest and one new decal carries the sheet. Both pieces remain cleanable throughout the flight. A strong draft can also move cardboard.
- A single gust raises a 1.2-second dust plume with a few live grains. Adjacent piles share its wake. The four-second funnel has its own animation. Both disappear automatically.

## Rendering

### Paper and dust

Doors, spacewind, breezes, fans, rift openings, powers and both kinds of whirlwind share `/datum/component/wind_flight`. A door pulse has its own clock, so it can affect a flying sheet without restarting a cast. Each delayed pulse checks the air path again before lifting a sheet or separating a pile. The eddies fade in under a second and the sheet coasts to a stop.

A fan steers the sheet continuously. Each sheet samples the combined current at its own tile at the start of a batch and again as it crosses each tile edge. Changing direction preserves momentum, height, rotation and the existing shadow.

In a fan current, each sheet drifts toward a point that moves across the passage. A slow sway and faster flutter set that point up to ten pixels from the center at full flow. A sheet's seed determines where it starts in the cycle. The fan steers toward the target without increasing the speed of the jet. Sideways momentum rolls the sheet into bends. Crossing a tile or casting another power keeps the flutter cycle running.

The solver advances in 1/120-second steps. Each tile crossing checks air connectivity and normal movement. A pickup or other external move ends the flight. The shadow fades with height. Landing removes the component and leaves the same cleanable scrap at its final offset. Settled scraps have no processing loop.

### Viewing distance and simultaneous casts

Each 200 ms batch advances all 24 physical steps. Nearby decals and all pickable items get four interpolated poses. A decal gets two farther out and one when distant or unwatched. Approaching within twelve tiles restores two poses and within four restores all four. Moving away takes six and fifteen tiles respectively to drop a level. Each change preserves the endpoint, shadow, spin and momentum.

The closest client eye on the same level sets the shared detail. Camera positions are sampled once per active tick and distances once per occupied tile. A nearby camera behind a wall can raise detail for other viewers. Sight, lighting and invisibility still belong to BYOND. There are no client-specific image copies. A rift continues to sample the remote appearance at the batch endpoint.

Simultaneous environmental calls to `cast_wind()` stagger Gust, Draw and Vortex across up to four ticks. A burst of twelve starts three per tick. Sound, animation and pickup start together, after a fresh air-path check. At the usual 20 server ticks per second the last group is scheduled 150 ms later. Scheduling pressure can add more delay. Aimed player actions, timed rift openings and direct `launch_wind()` calls remain immediate. A crowd using player actions together can still produce a spike.

### Dense piles

Up to 17 decorative pieces of each kind fly independently. Larger pickups keep at least 17 paths per kind, with up to ten neighboring pieces from the same quarter of one tile sharing a path and a shadow. A pile separates when the front reaches it. The heavy bases and light sheets fly in separate groups. Papers players can pick up, newsprint and cardboard keep individual flights. A second gust can redirect an existing group without counting its passengers again.

Each group has a moving scrap that carries the other original decals. A pool supplies exact paper sprites on demand at nine anchor points for five scraps and both cutouts of six paper piles, up to 153 combinations. Their BYOND animation loops fold and spin the shapes between movement updates. The group crosses a door or chooses a branch as one unit. Only the carrier has a separate collision check while airborne.

With nine decorative passengers, a single animated sprite draws the nine folds at 20 fps. Twelve loops vary their phases and speeds. These loops use the same five cutouts and nine sectors, so the particular cutout in a sector can differ from the one that lands. Removing one passenger restores the eight survivors' individual sprites immediately. Smaller groups and all torn halves always use the exact cutouts.

On landing, each passenger becomes an individual cleanable decal again at its visible anchor. At a tile edge the final few pixels ease inward onto the last passable tile. The client controls the exact spin and flutter, so the resting angle can differ from the final particle pose. Removing a passenger removes its visual. Picking up or teleporting the carrier drops its companions where it left.

### Shadows and gusts

The shadow is attached to the paper's `vis_contents`. It inherits translation, ignores the folding transform and subtracts the flight height to stay on the floor. This keeps shadows out of collision checks on crowded tiles.

The gust alternates edge-on and broadside poses, then lets the paper skid to rest. [Falling-plate experiments](https://ecommons.cornell.edu/entities/publication/06483654-e7b8-4900-8922-42bc3b6c7bfa) informed the combination of flutter and tumble. In the vortex each sheet accelerates into an elliptical orbit, then coasts as the column subsides. Height, rotation and radius vary with the material.

The original `icons/wind.dmi` contains 80 vortex frames and 24 gust frames at 20 fps. The vortex draws dust inward at the foot and up the outside of the column, following the [National Weather Service's description of dust devils](https://www.weather.gov/fgz/DustDevil). The frames combine a transparent dust skirt, rising wisps and faster grains. The visual extends beyond the center tile and can overlap scenery. Only the physical debris checks walls.

Stationary effects sample the source turf once. Rubble has a cool stone tint. Other tracked deposits use the dirt system's underfoot material and film color. Bare soil uses the mud palette, sand uses dust, volcanic ash uses ash and snow has an icy blue tint. These apply a 90% desaturation before tinting the sprite, preserving opacity and a little warmth in the highlights. Unmarked station floors keep the original artwork. The effect leaves the underlying material in place.

### Foliage

The pines use one continuous horizontal shear with the pivot a tenth of the sprite height above the bottom. Each tree has its own amplitude, delay and period. The horizontal offset is linear in height and the vertical coordinate is unchanged. Sine easing slows the crown near each turnaround.

Meridian sets `PIXEL_SCALE` on movable objects by default. The wind clears it on participating plants to use [bilinear sampling](https://ref.dm-lang.org/atom/var/appearance_flags). This softens fractional edges and avoids a row of needles snapping to the next pixel at once. [Linear matrix interpolation](https://ref.dm-lang.org/proc/animate) keeps the pivot still. Only the outdoor pine breeze loops while idle.

### Crimson Grid fog

[DarkPack's weather effect](https://github.com/Monkestation/crimson-grid/blob/476026f63d97ac788ecca69fc042f97da2353057/modular_darkpack/modules/weather/code/effects.dm) drifts a single 256×256 texture up to three tiles in each direction, then returns. Each leg lasts 10–20 seconds. The four alpha ranges are 5–21, 10–40, 20–80 and 60–252. Fog is decorative and click-through. It does not change gas composition or line of sight.

Each patch lives on the game plane at a fixed tile. Panning the camera translates the patch and the ground by the same amount. Its apparent depth comes from overlapping textures with independent drift, scale, rotation and opacity. At placement, walls, windows and even open doors limit its reach. Replacing a patch recalculates that footprint after construction. Gusts sample the surface tint and current air connections, turning along a wall or stopping at a dead end.

The port combines scale and rotation in one matrix, preserves mapped offsets and adds a brief displacement when wind touches the anchor. The original area's helper places one patch per open tile. Here `room.fog_setup()` samples a two-tile grid and skips occupied anchors. For the original coverage use `room.fog_setup(1)`. Keep the returned list and call `QDEL_LIST(patches)` on it to remove just the patches you added.

## Integration

The hooks are in `code/game/machinery/doors/door.dm`, `code/game/machinery/doors/airlock.dm`, `code/modules/atmospherics/environmental/LINDA_turf_tile.dm` and `code/game/objects/effects/spawners/random/trash.dm`. The cleanable initializer in `code/game/objects/effects/decals/cleanable.dm` skips the merge scan for nonmerging decals and beauty tracking for neutral ones. The focused tests are in `code/modules/unit_tests/vinde.dm`.

## Credits

The nine wind cues, animated surface debris, three channel symbols and the 20 fps Wind Wall, Updraft and Tempest loops in `wind_actions.dmi` and `channels.dmi` are original to Vinde.

The new water, fire, charge, earth and Guide animations and the Gather Water symbol are original to Vinde.

The five centered paper pieces in `icons/kinetic.dmi` are crops of the Crimson Grid / DarkPack paper sheet below. These pieces and their animations in `icons/flutter.dmi` retain the same attribution and CC BY-SA 3.0 license. The focus, action symbols and shadow are original to Vinde.

The [trash sheet](https://github.com/Monkestation/crimson-grid/blob/476026f63d97ac788ecca69fc042f97da2353057/modular_darkpack/modules/decor/icons/trash.dmi) and [fog sheet](https://github.com/Monkestation/crimson-grid/blob/476026f63d97ac788ecca69fc042f97da2353057/modular_darkpack/modules/weather/icons/fog.dmi) contain selected states from Crimson Grid / DarkPack at `476026f63d97` under [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/). Unused states were removed. The original import does not identify individual artists for the paper and fog. Later trash art is credited to INFRARED_BARON in [Mapping DLC 2026](https://github.com/Monkestation/crimson-grid/commit/394cfef1af8).

Fog adapts [FalloutFalcon's weather implementation](https://github.com/Monkestation/crimson-grid/commit/27a39641284) under [AGPL v3](https://www.gnu.org/licenses/agpl-3.0.html). The [DarkPack litter definitions](https://github.com/Monkestation/crimson-grid/blob/476026f63d97ac788ecca69fc042f97da2353057/modular_darkpack/modules/decor/code/trash.dm) and outdoor sway inspired the effect. The fan animation is original to Vinde. Meridian provides the foliage.
