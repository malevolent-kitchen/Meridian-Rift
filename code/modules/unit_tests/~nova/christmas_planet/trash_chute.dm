/datum/unit_test/christmas_chute/Run()
	var/obj/effect/portal/wind_rift/gate = open_christmas_planet(run_loc_floor_bottom_left)
	allocated += gate
	var/obj/structure/christmas_chute/bin/bin = locate() in range(17, gate.linked)
	var/obj/structure/christmas_chute/hole/hole = bin?.other
	TEST_ASSERT(istype(hole) && hole.other == bin && istype(get_area(hole), /area/christmas_planet/lost_property), "The bin and cave must connect both ways.")
	var/turf/approach = get_step(bin, SOUTH)
	var/mob/living/carbon/human/visitor = allocate(/mob/living/carbon/human/consistent, approach)
	var/obj/item/trash/candy/wrapper = allocate(__IMPLIED_TYPE__)
	visitor.put_in_hands(wrapper)
	wrapper.melee_attack_chain(visitor, bin)
	TEST_ASSERT_EQUAL(wrapper.loc, get_step(hole, EAST), "The discarded wrapper didn't make it through intact.")
	var/health = visitor.health
	bin.attack_hand(visitor)
	var/obj/effect/christmas_flight/chute/flight = visitor.loc
	TEST_ASSERT(istype(flight) && flight.origin == hole.loc && !flight.encounter, "The chute didn't launch the visitor from the cave wall.")
	var/turf/drift = flight.destination
	TEST_ASSERT((locate(/obj/effect/decal/chute_drift) in drift) && get_dir(hole, drift) == EAST, "The chute missed the drift.")
	flight.advance(flight.started + 1 SECONDS)
	TEST_ASSERT(visitor.loc == drift && visitor.IsKnockdown() && visitor.health == health, "The visitor didn't land safely in the snow.")
	visitor.SetKnockdown(0 SECONDS)
	visitor.get_up(instant = TRUE)
	visitor.forceMove(get_step(hole, EAST))
	var/standing_z = visitor.pixel_z
	hole.attack_hand(visitor)
	TEST_ASSERT_EQUAL(visitor.loc, bin.loc, "Climbing through the hole didn't bring the visitor back.")
	TEST_ASSERT(visitor.pixel_z >= standing_z + 5, "The visitor's boots stick out below the barrel.")
	TEST_ASSERT(visitor.Move(approach, SOUTH), "The visitor couldn't step out of the bin.")
	TEST_ASSERT_EQUAL(visitor.pixel_z, standing_z, "The visitor stayed raised after stepping out.")
	allocate(/obj/structure/table/wood, drift)
	bin.attack_hand(visitor)
	TEST_ASSERT_EQUAL(visitor.loc, approach, "The chute launched a rider onto an obstructed landing.")
