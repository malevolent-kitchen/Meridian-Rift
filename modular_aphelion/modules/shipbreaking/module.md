## Shipbreaking

Module ID: SHIPBREAKING

### Description:

Shipbreaking from Doppler Shift. A salvage crew builds a bay with a docking clamp and a salvage console, calls in
derelict ships, takes them apart with salvage tools and demolition charges, and sells or recycles what comes off. Port
Tarkon has a salvage bay of its own.

- **The bay.** The console calls one ship at a time into its clamp's dock, and only while nobody is in the bay. Each
  ship gets a name, a prior owner with its colours, and wear: rust, dust, cobwebs and dead lights. The console prints a
  ticket that lists the ship's hazards. Clearing the bay deletes the ship. The console refuses while anything living,
  the nuke or its disk, or anything else that must not be deleted is aboard, even inside a closet or a mech.
- **Demolition charges** only go off on a salvage ship, or outside any shuttle away from the station, CentCom and
  reserved z-levels, unless emagged. Admins are told of every plant off a salvage ship, and of every emagged one.
- **Hazards and munitions** aboard go off when they are cut, shot, shocked, burned or blown up.
- **EVA handrails** run along the ships, the piledriver wreck and Port Tarkon. The two ruins' suit storage units hold
  an engineering MODsuit, a gas mask and an oxygen tank.
- **Epic loot** adds loot containers and the loot found in them. tg's maintenance crate, closet and box spawners can
  roll a container, whether mapped or rolled by another spawner. A container fills when first opened, and again when
  opened empty once 15 to 30 minutes have passed since its last fill. The ships' crates roll epic loot items too.

### TG Proc/File Changes:

- `code/game/machinery/recycler.dm`: `eat()` recycles non-items with `TRAIT_RECYCLE_LIKE_ITEM` like items.
- `code/_globalvars/traits/_traits.dm`, `code/_globalvars/traits/admin_tooling.dm`: `TRAIT_RECYCLE_LIKE_ITEM`.
- `code/datums/storage/subtypes/bags.dm`: construction bags hold nanocarbon shards, demolition charges and their
  detonator, and epic loot of any size except the two bulky ship parts.
- `tgui/packages/tgui/interfaces/Fabrication/MaterialIcon.tsx`: aluminum and nanocarbon icons.

### Modular Overrides:

- `/obj/machinery/recycler/CanAllowThrough()`: salvage structures enter a recycler from any side.
- `/datum/asset/spritesheet_batched/sheetmaterials/create_spritesheets()`: adds the salvage stacks to the material icons
  fabricators show.
- `New()` on `/datum/techweb_node/mining`, `/datum/techweb_node/mod_engi` and `/datum/techweb_node/plasma_mining`: the
  salvage designs.
- `Initialize()` on `/obj/effect/spawner/random/trash/box`, `/obj/effect/spawner/random/structure/crate_loot` and
  `/obj/effect/spawner/random/structure/closet_maintenance`: adds the epic loot containers to tg's loot lists.

### Defines:

- `code/__DEFINES/~aphelion_defines/shipbreaking.dm`

### Included files that are not contained in this module:

- `strings/aphelion/salvage_shuttle.json`
- `_maps/RandomRuins/SpaceRuins/nova/piledriver_wreck.dmm`
- `_maps/RandomRuins/SpaceRuins/nova/port_tarkon.dmm`
- `_maps/shuttles/nova/salvage/*.dmm`
- `tgstation.dme`
