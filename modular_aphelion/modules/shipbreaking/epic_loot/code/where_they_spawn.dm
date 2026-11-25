// Epic loot containers join three tg maintenance spawners. Each adds its entry before tg's list rolls, so tg's own
// entries are never copied here and can't fall out of step.

/** Adds the loot containers to the box spawner's list before it rolls. */
/obj/effect/spawner/random/trash/box/Initialize(mapload)
	loot[/obj/effect/spawner/random/epic_loot/random_maint_loot_structure] = 3
	return ..()

/** Adds the loot containers to the loot crate spawner's list before it rolls. */
/obj/effect/spawner/random/structure/crate_loot/Initialize(mapload)
	loot[/obj/effect/spawner/random/epic_loot/random_maint_loot_structure] = 30
	return ..()

/** Adds the loot containers to the maintenance closet spawner's list before it rolls. */
/obj/effect/spawner/random/structure/closet_maintenance/Initialize(mapload)
	loot[/obj/effect/spawner/random/epic_loot/random_maint_loot_structure] = 15
	return ..()
