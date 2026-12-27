## Title: Gunpoint

MODULE ID: GUNHUD

### Description:

Adds a dynamic hud system for energy and some ballistics guns.

### TG Proc Changes:

- N/A

### Defines:

`.code__DEFINES\atom_hud.dm` > `#define AMMO_HUD "25"`

`.code\modules\projectiles\guns\ballistic.dm` > `/obj/item/gun/ballistic/examine(mob/user)`

### Master file additions

- Hud directory > `_defines.dm`, `human.dm`, `hud.dm`
- `modular/overrides/code/game/objects/items/tools/engineering/weldingtool.dm` registers the reagent signal and adds the ammo HUD in `Initialize()`. `set_welding()` refreshes the HUD.
- `modular\overrides\code\modules\projectiles\guns\ballistic.dm`: `proc/eject_magazine`, `proc/insert_magazine`
- `modular\overrides\code\modules\projectiles\guns\energy.dm`: `proc/process`, `proc/select_fire`

### Included files that are not contained in this module:

- N/A

### Credits:

Gandalf2k15 - OG creation.
Larentoun - modularisation
