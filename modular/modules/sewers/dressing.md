# Sewer dressing

The sprites come from Crimson Grid at revision `476026f63d97ac788ecca69fc042f97da2353057`. The module's sheets are in `icons/dressing/`. State names and directional frames match the source sheets.

## Mapper paths

Place graffiti and wall facings on the floor tile immediately south of the wall. Large graffiti is centered over the placement tile. For variations on static props, set `icon_state` in the map. Fences and doors support the four cardinal directions.

| Mapper path | States |
| --- | --- |
| `/obj/effect/decal/cleanable/sewer/trash` | `trash1`–`trash30` |
| `/obj/effect/decal/cleanable/sewer/trash/big` | `bigtrash1`–`bigtrash12` |
| `/obj/effect/decal/cleanable/sewer/litter` | `paper1`–`paper6` |
| `/obj/effect/decal/cleanable/sewer/cardboard` | `cardboard1`–`cardboard5` |
| `/obj/effect/decal/fakelattice/sewer` | `lattice-255` by default. Nonblocking, uses the existing lattice sheet. |
| `/obj/effect/decal/sewer/pallet` | `under1`, `under2` |
| `/obj/effect/decal/sewer/graffiti` | `graffiti1`–`graffiti14` |
| `/obj/effect/decal/sewer/graffiti/large` | `graffiti1`–`graffiti3` |
| `/obj/effect/decal/sewer/facing` | `wallpaper-stone`, `wallpaper-stone_low`, `wallpaper-stone_low_tilt`, `wallpaper-stripe`, `wallpaper-stripe_low`. Use `/low` or `/striped` for preselected variants. |
| `/obj/effect/decal/sewer/wall_shadow` | `shadow`, `shadow-alt`. Use `/low` for `shadow_low`. |
| `/obj/structure/fluff/sewer/trash_bags` | `garbage1`–`garbage6` |
| `/obj/structure/fluff/sewer/dumpster` | `garbage`. Use `/open` for `garbageopen`. |
| `/obj/structure/fluff/sewer/barrel` | `barrel1`–`barrel12` |
| `/obj/structure/fluff/sewer/barrel/plural` | `barrels1`–`barrels18` |
| `/obj/structure/fluff/sewer/barrel/rusty` | `rustybarrels1`–`rustybarrels6` |
| `/obj/structure/fluff/sewer/pallet_stack` | `pallets1`, `pallets2` |
| `/obj/structure/fluff/sewer/manhole` | `manhole_closed`. Use `/open` for `manhole_open` and `/open/uncovered` for `manhole_hole`. |
| `/obj/structure/fluff/sewer/manhole/hatch` | `hatch_closed`. Use `/open` for `hatch_open`. The sheet also has `bunker_closed`, `bunker_open`, `manhole_open_old` and `manhole-snow`. |
| `/obj/structure/fluff/sewer/ladder` | `ladder10`, `ladder00`, `ladder11`, `ladder01`, `ladder11_old`, `ladder01_old`, `ladder_rim`, `ladder_hole` |
| `/obj/structure/fluff/sewer/grate` | `grate`. Use `/rusty` for `grate-rust`. |
| `/obj/structure/fluff/sewer/grate/round` | `grate_round`. Use `/rusty` for `grate_round-rust`. |
| `/obj/structure/fluff/sewer/grate/drain` | `grate_small`. Use `/rusty` for `grate_small-rust`. |
| `/obj/structure/fluff/sewer/fence` | `fence`. Use `/corner` for `fence_corner`. |
| `/obj/structure/fluff/sewer/fence/tall` | The 32 × 48 version used throughout the sewers. Includes `fence`, `fence_corner`, `fence_end`, `lowfence` and `lowfence_corner`. |
| `/obj/structure/fluff/sewer/rock` | `rock1`–`rock9`, `smallrock1`–`smallrock6`. The `/large` sheet has `rock1`–`rock4` and `stalagmite1`–`stalagmite5`. |
| `/obj/structure/fluff/sewer/low_wall` | Brick, `/old`, `/junk`, `/junk/alt` and `/bar`. All five automatically join adjacent low walls and stone platforms. |
| `/obj/structure/mineral_door/sewer` | Default metal door, `door-1` closed and `door-0` open. |
| `/obj/structure/mineral_door/sewer/old` | Old utility door, `old-1` and `old-0`. |
| `/obj/structure/mineral_door/sewer/prison` | Barred door, `prison-1` and `prison-0`. |
| `/obj/structure/mineral_door/sewer/reinforced` | Reinforced door, `reinf-1` and `reinf-0`. |
| `/obj/structure/mineral_door/sewer/simple` | Green service door, `cam-1` and `cam-0`. |
| `/obj/structure/mineral_door/sewer/wood` | Wooden door, `wood-1` and `wood-0`. |
| `/obj/structure/mineral_door/sewer/wood/old` | Weathered wooden door, `oldwood-1` and `oldwood-0`. |
| `/obj/structure/mineral_door/sewer/glass` | Metal door with glass panes, `glass_blue-1` and `glass_blue-0`. |
| `/obj/structure/mineral_door/sewer/wood_glass` | Wooden door with glass panes, `glass-1` and `glass-0`. |

The low-wall sheets have 47 junction states each. A north-south run uses `wall-3`, and an east-west run uses `wall-12`.

The doors use standard hand operation without power. The barred door blocks people when closed and always passes air, water and light. The glass-paneled doors let light through but still seal the room. The door table lists the original Crimson Grid state names. The sheet also contains the open and transition states used by the Meridian door parent.

The ladder, manholes, and dumpster are static props. Trash, litter, and cardboard use standard cleanable decals.

## Source sheets

| Module sheet | Crimson Grid source |
| --- | --- |
| `trash.dmi`, `grate.dmi`, `barrels.dmi`, `fence.dmi` | Same filenames under `modular_darkpack/modules/decor/icons/` |
| `pallet.dmi`, `pallet_stack.dmi` | `modular_darkpack/modules/decor/icons/alleyway.dmi`, `alleyway_32x48.dmi` |
| `wall_shadow.dmi` | `modular_darkpack/modules/decor/icons/decals.dmi` |
| `wallpaper.dmi` | `modular_darkpack/modules/walls/icons/wallpaper.dmi` |
| `fence_tall.dmi` | `modular_darkpack/modules/deprecated/icons/32x48.dmi` |
| `rocks.dmi`, `cave.dmi` | `modular_darkpack/modules/decor/icons/flora.dmi`, `flora64x64.dmi` |
| `graffiti.dmi`, `graffiti_large.dmi` | `modular_darkpack/modules/deprecated/icons/32x48.dmi`, `64x64.dmi` |
| `doors.dmi` | `modular_darkpack/modules/deprecated/icons/doors.dmi` |
| `dumpster.dmi` | `modular_darkpack/master_files/icons/obj/storage/crates32x32.dmi` |
| `access.dmi` | `modular_darkpack/modules/z_travel/icons/ladders.dmi` |
| `low_wall.dmi` | `icons/obj/smooth_structures/darkpack/wall/brick/low_wall.dmi` |
| `low_wall_old.dmi` | `icons/obj/smooth_structures/darkpack/wall/brick_old/low_wall.dmi` |
| `low_wall_junk.dmi`, `low_wall_junk_alt.dmi`, `low_wall_bar.dmi` | `icons/obj/smooth_structures/darkpack/wall/{junk,junk_alt,bar}/low_wall.dmi` |
| Existing lattice sheet | `icons/obj/smooth_structures/lattice.dmi`, matching all 47 states in both repositories |
