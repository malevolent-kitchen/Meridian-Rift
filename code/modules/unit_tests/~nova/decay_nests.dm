/datum/unit_test/decay_nest_factions/Run()
	var/mob/living/carbon/human/intruder = allocate(__IMPLIED_TYPE__)
	var/mob/living/basic/cockroach/roach = allocate(__IMPLIED_TYPE__)
	var/mob/living/basic/axolotl/axolotl = allocate(__IMPLIED_TYPE__)
	var/turf/nest_tile = get_step(run_loc_floor_bottom_left, NORTH)
	var/obj/structure/mob_spawner/nest = SSdecay.spawn_nest(nest_tile, /obj/structure/mob_spawner/rats)
	TEST_ASSERT_NOTNULL(nest, "Failed to place a maintenance nest.")

	var/turf/nearby = get_step(run_loc_floor_bottom_left, EAST)
	roach.forceMove(nearby)
	axolotl.forceMove(nearby)
	TEST_ASSERT_EQUAL(nest.spawned_mobs, 0, "Maintenance wildlife triggered a nest.")
	intruder.forceMove(nest_tile)
	TEST_ASSERT_EQUAL(nest.spawned_mobs, 1, "Friendly movement put the nest on cooldown.")

	var/mob/living/basic/mouse/rat/rat = locate() in nest_tile
	TEST_ASSERT_NOTNULL(rat, "The nest did not spawn a rat.")
	TEST_ASSERT(rat.faction_check_atom(roach), "The rat can hunt maintenance wildlife.")
