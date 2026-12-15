/// A dry airlock in the closed position touches water on its face unless another seal blocks contact.
/datum/unit_test/liquid_pool/electric_door
	var/hits = 0

/datum/unit_test/liquid_pool/electric_door/proc/count_shock()
	SIGNAL_HANDLER
	hits++

/datum/unit_test/liquid_pool/electric_door/Run()
	var/turf/frame = run_loc_floor_bottom_left
	var/turf/edge = get_step(frame, EAST)
	var/turf/room = get_step(edge, EAST)
	var/obj/machinery/door/airlock/gate = EASY_ALLOCATE()
	var/obj/machinery/door/window/screen = allocate(__IMPLIED_TYPE__, edge, WEST)
	screen.set_density(TRUE)
	frame.immediate_calculate_adjacent_turfs()
	fill(list(edge, room), list(/datum/reagent/water = 100))
	var/mob/living/carbon/human/consistent/first = allocate(__IMPLIED_TYPE__, edge)
	var/mob/living/carbon/human/consistent/second = allocate(__IMPLIED_TYPE__, room)
	var/mob/living/carbon/human/consistent/insulated = allocate(__IMPLIED_TYPE__, room)
	TEST_ASSERT(first.equip_to_slot_if_possible(allocate(/obj/item/clothing/gloves/color/yellow), ITEM_SLOT_GLOVES), "Could not equip insulated gloves")
	TEST_ASSERT(insulated.equip_to_slot_if_possible(allocate(/obj/item/clothing/suit/armor/balloon_vest), ITEM_SLOT_OCLOTHING), "Could not equip an insulating suit")
	first.start_pulling(second)
	TEST_ASSERT_EQUAL(first.pulling, second, "The waders were not connected")
	RegisterSignal(first, COMSIG_LIVING_ELECTROCUTED, PROC_REF(count_shock))
	RegisterSignal(second, COMSIG_LIVING_ELECTROCUTED, PROC_REF(count_shock))

	gate.set_machine_stat(gate.machine_stat & ~NOPOWER)
	SSliquids.run_electricity()
	TEST_ASSERT_EQUAL(hits, 0, "An ordinary door shocked the room")
	gate.set_electrified(MACHINE_ELECTRIFIED_PERMANENT)
	SSliquids.run_electricity()
	TEST_ASSERT_EQUAL(hits, 0, "A dry door conducted through a second seal")
	screen.set_density(FALSE)
	edge.immediate_calculate_adjacent_turfs()
	gate.set_machine_stat(gate.machine_stat | NOPOWER)
	SSliquids.run_electricity()
	TEST_ASSERT_EQUAL(hits, 0, "An unpowered door conducted")
	gate.set_machine_stat(gate.machine_stat & ~NOPOWER)
	SSliquids.run_electricity()
	TEST_ASSERT_EQUAL(hits, 2, "The pulling pair should each take one shock")
	TEST_ASSERT(first.get_fire_loss() > second.get_fire_loss() && second.get_fire_loss() > 0, "Gloves stopped conduction or distance did not reduce it")
	TEST_ASSERT_EQUAL(insulated.get_fire_loss(), 0, "A shock bypassed the suit")
	SSliquids.run_electricity()
	TEST_ASSERT_EQUAL(hits, 2, "The same waders were shocked again during cooldown")

/// Install a second cable layer after the flood. The floor, grid and wet path can change independently.
/datum/unit_test/liquid_pool/electric_cable
	normal_floor_required = TRUE

/datum/unit_test/liquid_pool/electric_cable/Run()
	var/turf/left = run_loc_floor_bottom_left
	var/turf/right = get_step(left, EAST)
	var/list/tiles = list(left, right)
	isolate(tiles)
	allocate(/obj/structure/cable, left)
	fill(tiles, list(/datum/reagent/water = 100))
	// Basic mobs immediately convert burn damage to brute damage.
	var/mob/living/basic/pet/dog/corgi/dog = allocate(__IMPLIED_TYPE__, right)
	var/obj/structure/cable/layer1/wire = allocate(__IMPLIED_TYPE__, left)
	var/datum/powernet/grid = allocate(__IMPLIED_TYPE__)
	grid.add_cable(wire)
	grid.avail = 50 KILO WATTS
	SSliquids.run_electricity()
	TEST_ASSERT_EQUAL(dog.get_brute_loss(), 0, "A covered cable charged the room")

	left.ChangeTurf(/turf/open/floor/plating, flags = CHANGETURF_INHERIT_AIR)
	// ChangeTurf adds this task to the SSair queue. The test advances only SSliquids.
	left.immediate_calculate_adjacent_turfs()
	TEST_ASSERT_NOTNULL(settle(tiles), "The exposed floor did not rejoin the wet room")
	SSliquids.run_electricity(budget = 1)
	grid.avail = 0
	SSliquids.run_electricity()
	TEST_ASSERT_EQUAL(dog.get_brute_loss(), 0, "A disconnected grid shocked a target after the pause")
	grid.avail = 50 KILO WATTS
	var/turf/open/floor/catwalk_floor/catwalk = left.ChangeTurf(/turf/open/floor/catwalk_floor, flags = CHANGETURF_INHERIT_AIR)
	left.immediate_calculate_adjacent_turfs()
	TEST_ASSERT_NOTNULL(settle(tiles), "The catwalk did not rejoin the wet room")
	SSliquids.run_electricity()
	TEST_ASSERT_EQUAL(dog.get_brute_loss(), 0, "Visible cable under a closed catwalk conducted")
	catwalk.screwdriver_act(dog, allocate(/obj/item/screwdriver, right))
	var/obj/machinery/door/window/barrier = allocate(__IMPLIED_TYPE__, left, EAST)
	barrier.set_density(TRUE)
	left.immediate_calculate_adjacent_turfs()
	TEST_ASSERT_NOTEQUAL(left.lgroup, right.lgroup, "The windoor did not split the water")
	SSliquids.run_electricity()
	TEST_ASSERT_EQUAL(dog.get_brute_loss(), 0, "A cable charged the isolated half of a split pool")
	barrier.set_density(FALSE)
	left.immediate_calculate_adjacent_turfs()
	TEST_ASSERT_NOTNULL(settle(tiles), "The two halves did not rejoin")
	for(var/trait in list(TRAIT_MOVE_FLYING, TRAIT_MOB_ELEVATED, TRAIT_SHOCKIMMUNE))
		ADD_TRAIT(dog, trait, TRAIT_GENERIC)
		SSliquids.run_electricity()
		TEST_ASSERT_EQUAL(dog.get_brute_loss(), 0, "A basic mob with [trait] took damage")
		REMOVE_TRAIT(dog, trait, TRAIT_GENERIC)
	SSliquids.run_electricity()
	TEST_ASSERT(dog.get_brute_loss() > 0, "A grounded basic mob escaped the reconnected cable")
	TEST_ASSERT(!dog.has_movespeed_modifier(/datum/movespeed_modifier/status_effect/water_slowdown), "Electrical tracking slowed a basic mob")
	dog.forceMove(get_step(right, NORTH))
	TEST_ASSERT(!dog.has_status_effect(/datum/status_effect/water_affected), "The basic mob kept its contact on dry land")

/// Only charged equipment under water trips. No mob must be present.
/datum/unit_test/liquid_pool/electric_storage/Run()
	var/turf/low = run_loc_floor_bottom_left
	var/turf/high = get_step(low, EAST)
	var/obj/machinery/power/terminal/terminal = allocate(__IMPLIED_TYPE__, get_step(low, NORTH))
	terminal.setDir(SOUTH)
	var/obj/machinery/power/smes/full/bank = EASY_ALLOCATE()
	var/area/room = get_area(high)
	TEST_ASSERT_NULL(room.apc, "The test requires an empty APC slot")
	var/lights = room.power_light
	var/equipment = room.power_equip
	var/environment = room.power_environ
	var/obj/machinery/power/apc/panel = allocate(__IMPLIED_TYPE__, high)
	panel.cell = new /obj/item/stock_parts/power_store/battery(panel)
	panel.set_machine_stat(panel.machine_stat & ~MAINT)
	panel.operating = TRUE
	low.add_liquid(/datum/reagent/water, 189, no_react = TRUE)
	high.add_liquid(/datum/reagent/water, 289, no_react = TRUE)
	SSliquids.run_electricity()
	var/dry = !panel.failure_timer && bank.input_attempt && bank.output_attempt
	low.add_liquid(/datum/reagent/water, 1, no_react = TRUE)
	high.add_liquid(/datum/reagent/water, 1, no_react = TRUE)
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, high)
	SSliquids.run_electricity()
	var/blackout = panel.failure_timer
	var/list/after_short = bank.ui_data()
	SSliquids.run_electricity()
	var/list/after_repeat = bank.ui_data()
	qdel(panel)
	room.power_light = lights
	room.power_equip = equipment
	room.power_environ = environment
	room.power_change()
	TEST_ASSERT(dry, "Power tripped before reaching the equipment")
	TEST_ASSERT(blackout > 0 && user.get_fire_loss() > 0, "The wall APC failed to trip and shock the wader")
	TEST_ASSERT(!bank.input_attempt && !bank.output_attempt, "A submerged SMES kept its breakers on in an empty pool")
	TEST_ASSERT_EQUAL(after_short["charge"], after_repeat["charge"], "The tripped SMES discharged again")
