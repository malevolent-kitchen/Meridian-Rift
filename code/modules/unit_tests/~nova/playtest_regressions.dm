/datum/unit_test/slime_vacuum_stasis/Run()
	var/mob/living/basic/slime/slime = EASY_ALLOCATE()
	slime.apply_status_effect(/datum/status_effect/grouped/stasis, STASIS_SLIME_BZ)
	slime.moveToNullspace()
	slime.handle_slime_stasis()
	TEST_ASSERT(!slime.has_status_effect(/datum/status_effect/grouped/stasis), "The slime stayed in BZ stasis without air.")

/datum/unit_test/radiation_zero_threshold/Run()
	var/datum/radiation_pulse_information/pulse = allocate(__IMPLIED_TYPE__)
	pulse.threshold = 0
	pulse.chance = 100
	TEST_ASSERT_EQUAL(get_perceived_radiation_danger(pulse, 0), PERCEIVED_RADIATION_DANGER_MEDIUM, "A blocked pulse gave the wrong reading.")
	TEST_ASSERT_EQUAL(get_perceived_radiation_danger(pulse, 1), PERCEIVED_RADIATION_DANGER_EXTREME, "An unshielded pulse gave the wrong reading.")

/datum/unit_test/spraycan_exposure
	var/dose = 0

/datum/unit_test/spraycan_exposure/Run()
	var/mob/living/carbon/human/consistent/user = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/target = EASY_ALLOCATE()
	var/obj/item/toy/crayon/spraycan/can = EASY_ALLOCATE()
	can.is_capped = FALSE
	RegisterSignal(target, COMSIG_ATOM_EXPOSE_REAGENTS, PROC_REF(record_dose))
	can.use_on(target, user, list())
	TEST_ASSERT_EQUAL(dose, 10, "The spray dose must match the ten charges that the can used.")
	can.charges_left = 3
	dose = 0
	can.use_on(target, user, list())
	TEST_ASSERT_EQUAL(dose, 3, "The last spray must use only the remaining charges.")

/datum/unit_test/spraycan_exposure/proc/record_dose(atom/target, list/reagents)
	SIGNAL_HANDLER
	for(var/reagent in reagents)
		dose += reagents[reagent]
	return COMPONENT_NO_EXPOSE_REAGENTS

/datum/unit_test/painted_power_cell/Run()
	var/mob/living/carbon/human/consistent/user = EASY_ALLOCATE()
	var/obj/item/toy/crayon/spraycan/can = EASY_ALLOCATE()
	var/obj/item/stock_parts/power_store/cell/bluespace/cell = EASY_ALLOCATE()
	can.is_capped = FALSE
	can.set_painting_tool_color("#FFF200")
	TEST_ASSERT_EQUAL(can.use_on(cell, user, list()), ITEM_INTERACT_SUCCESS, "The spraycan could not paint the cell.")
	TEST_ASSERT(cell.atom_colours?[WASHABLE_COLOUR_PRIORITY], "The cell did not take the paint.")
	TEST_ASSERT_EQUAL(can.charges_left, can.charges - 2, "Painting the cell should cost two charges.")

	var/charge_before = cell.charge()
	var/drained = cell.use(100, force = TRUE)
	TEST_ASSERT(!QDELETED(cell), "Drawing power destroyed the painted cell.")
	TEST_ASSERT_EQUAL(cell.reagents.total_volume, 0, "Paint entered the cell.")
	TEST_ASSERT_EQUAL(drained, 100, "The painted cell did not supply the requested power.")
	TEST_ASSERT_EQUAL(cell.charge(), charge_before - drained, "The painted cell lost the wrong amount of charge.")

	var/obj/item/reagent_containers/cup/beaker/beaker = EASY_ALLOCATE()
	can.use_on(beaker, user, list())
	TEST_ASSERT_EQUAL(beaker.reagents.total_volume, 1, "An open beaker should still collect one unit of spray.")

/datum/unit_test/painting_destruction/Run()
	var/obj/structure/sign/painting/painting = EASY_ALLOCATE()
	var/turf/location = get_turf(painting)
	var/obj/item/canvas/canvas = allocate(/obj/item/canvas, painting)
	painting.current_canvas = canvas
	painting.take_damage(INFINITY, BRUTE, BOMB, sound_effect = FALSE)
	TEST_ASSERT(QDELETED(painting), "The painting survived destruction.")
	TEST_ASSERT_EQUAL(canvas.loc, location, "The frame did not release the canvas.")
	TEST_ASSERT_NULL(locate(/obj/item/wallframe/painting) in location, "The destroyed painting dropped a broken frame.")

	var/obj/structure/sign/painting/intact = EASY_ALLOCATE()
	intact.update_integrity(10)
	intact.deconstruct(TRUE)
	var/obj/item/wallframe/painting/frame = locate() in location
	TEST_ASSERT_NOTNULL(frame, "Disassembly did not return the frame.")
	TEST_ASSERT_EQUAL(frame.get_integrity(), 10, "Disassembly changed the integrity of the frame.")

/datum/unit_test/wallmount_map_edge/Run()
	var/turf/edge = locate(1, world.maxy, run_loc_floor_bottom_left.z)
	var/obj/structure/sign/painting/large/frame = allocate(__IMPLIED_TYPE__, edge)
	frame.setDir(NORTH)
	var/list/candidates = call(frame, TYPE_PROC_REF(/obj, get_turfs_to_mount_on))()
	TEST_ASSERT(islist(candidates) && !length(candidates), "An outward-facing frame returned a nonexistent neighbor.")

	frame.pixel_y = 29
	candidates = call(frame, TYPE_PROC_REF(/obj, get_turfs_to_mount_on))()
	TEST_ASSERT_EQUAL(length(candidates), 1, "Only the frame's own turf should remain at the map edge.")
	TEST_ASSERT_EQUAL(candidates[1], edge, "The frame lost its fallback turf.")

/datum/unit_test/wall_healer_user_deletion/Run()
	var/mob/living/carbon/human/consistent/user = EASY_ALLOCATE()
	var/obj/machinery/wall_healer/free/healer = EASY_ALLOCATE()
	healer.set_using_mob(user)
	var/datum/progressbar/bar = user.progressbars[healer][1]
	TEST_ASSERT_NOTNULL(bar, "The wall healer did not start a progress bar.")
	qdel(user)
	TEST_ASSERT(QDELETED(bar), "The progress bar survived its user.")

/// Replacing the floor deletes the leash first. Deleting it again on release is a runtime, which fails the test.
/datum/unit_test/goliath_tentacle_leash/Run()
	var/mob/living/carbon/human/consistent/victim = EASY_ALLOCATE()
	var/obj/effect/goliath_tentacle/tentacle = EASY_ALLOCATE()
	var/obj/item/restraints/legcuffs/goliath_tentacle/trap = EASY_ALLOCATE(victim, tentacle)
	TEST_ASSERT_EQUAL(victim.legcuffed, trap, "The tentacle should restrain the victim")
	run_loc_floor_bottom_left.ChangeTurf(run_loc_floor_bottom_left.type, flags = CHANGETURF_FORCEOP)
	TEST_ASSERT_NULL(victim.legcuffed, "Replacing the anchor should free the victim")

/datum/unit_test/circuit_multitool_radial/Run()
	var/mob/living/carbon/human/consistent/user = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/target = EASY_ALLOCATE()
	var/obj/item/multitool/circuit/tool = EASY_ALLOCATE()
	var/obj/item/crowbar/crowbar = EASY_ALLOCATE()
	user.put_in_active_hand(tool)
	target.put_in_active_hand(crowbar)

	tool.mark_mob_or_contents(user, target)
	TEST_ASSERT_NULL(tool.marked_atom, "The multitool marked a target without a selection.")

	target.dropItemToGround(crowbar)
	tool.mark_mob_or_contents(user, target)
	TEST_ASSERT_EQUAL(tool.marked_atom, target, "The multitool should mark the mob when it is the only choice.")

/datum/turf_reservation/atmos_test
	turf_type = /turf/open/indestructible
	var/exposed_early = FALSE

/// Run the atmos rebuild that can happen when the search for the next level yields.
/datum/turf_reservation/atmos_test/_reserve_area(width, height, zlevel)
	if(length(bottom_left_turfs))
		var/turf/upper = bottom_left_turfs[1]
		exposed_early = !isnull(SSmapping.get_reservation_from_turf(upper))
		upper.immediate_calculate_adjacent_turfs()
	return ..()

/datum/unit_test/reservation_multiz/Run()
	var/datum/turf_reservation/atmos_test/stack = SSmapping.request_turf_block_reservation(2, 2, 2, reservation_type = /datum/turf_reservation/atmos_test)
	TEST_ASSERT_NOTNULL(stack, "Could not reserve two levels.")
	allocated += stack
	TEST_ASSERT(!stack.exposed_early, "Mapping exposed the upper floor before the lower level had bounds.")

	var/turf/upper = stack.top_right_turfs[1]
	var/turf/lower = stack.top_right_turfs[2]
	TEST_ASSERT_EQUAL(get_step_multiz(upper, DOWN), lower, "Stepping down lost the offset within the reservation.")
	TEST_ASSERT_EQUAL(get_step_multiz(lower, UP), upper, "Stepping up did not return to the same tile.")
	TEST_ASSERT_NULL(get_step_multiz(upper, UP), "The top level links past the reservation.")
	TEST_ASSERT_NULL(get_step_multiz(lower, DOWN), "The bottom level links past the reservation.")

/datum/unit_test/holodeck_power/Run()
	var/area/station/holodeck/holodeck = GLOB.areas_by_type[/area/station/holodeck/rec_center]
	if(!holodeck) // not every map has one
		return
	TEST_ASSERT(holodeck.linked, "The holodeck lost its console while the server started.")
	var/obj/machinery/recharger/recharger = allocate(__IMPLIED_TYPE__, locate(/turf/open) in holodeck)
	TEST_ASSERT(recharger.is_operational, "A machine in the holodeck has no power.")
	TEST_ASSERT_EQUAL(recharger.use_energy(100), 100, "A machine in the holodeck could not draw energy.")
