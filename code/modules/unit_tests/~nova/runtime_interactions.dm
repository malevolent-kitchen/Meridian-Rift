/// Every possible random roll must be a constructible bounty.
/datum/unit_test/bounty_job_pool/Run()
	var/datum/id_trim/job/cargo_technician/trim = allocate(/datum/id_trim/job/cargo_technician)
	for(var/job in 1 to MAXIMUM_BOUNTY_JOBS)
		TEST_ASSERT(ispath(trim.get_random_bounty_type(job), /datum/bounty), "No bounty for job [job].")
	TEST_ASSERT(ispath(trim.get_random_bounty_type(CIV_JOB_VIRO), /datum/bounty/virus), "Virology needs a virus bounty.")

/datum/unit_test/chair_material_return/Run()
	var/obj/structure/chair/comfy/brown/chair = allocate(/obj/structure/chair/comfy/brown)
	chair.buildstackamount = 0
	chair.deconstruct(FALSE)
	TEST_ASSERT_NULL(locate(/obj/item/stack/sheet/iron) in run_loc_floor_bottom_left, "A no-salvage chair produced iron.")
	chair = allocate(/obj/structure/chair/comfy/brown)
	chair.deconstruct(TRUE)
	var/obj/item/stack/sheet/iron/sheets = locate() in run_loc_floor_bottom_left
	TEST_ASSERT_EQUAL(sheets?.amount, 2, "A normal chair should return two sheets.")

/datum/unit_test/assassination_death/Run()
	var/mob/living/carbon/human/consistent/target = EASY_ALLOCATE()
	target.mind_initialize()
	var/datum/objective/assassinate/objective = new
	objective.target = target.mind
	objective.update_explanation_text()
	objective.update_explanation_text()
	var/mob/living/carbon/human/consistent/other = EASY_ALLOCATE()
	other.death()
	TEST_ASSERT(!objective.completed, "An unrelated death completed the objective.")
	var/datum/objective/assassinate/captain_replacement/replace_captain = new
	replace_captain.target = target.mind
	target.death()
	TEST_ASSERT(objective.completed, "The target only needs to die once.")
	TEST_ASSERT(!replace_captain.check_completion(), "Replacing the captain still requires the gold ID.")
	qdel(replace_captain)
	qdel(objective)

/datum/unit_test/anomalock_emp/Run()
	var/obj/item/organ/heart/cybernetic/anomalock/heart = EASY_ALLOCATE()
	var/obj/item/assembly/signaler/anomaly/flux/core = EASY_ALLOCATE()
	core.forceMove(heart)
	core.forceMove(run_loc_floor_bottom_left)
	TEST_ASSERT(SEND_SIGNAL(heart, COMSIG_ATOM_PRE_EMP_ACT, 1) & EMP_PROTECT_SELF, "Removing a flux core removed the heart's own protection.")

/datum/unit_test/throw_stack_from_pile
	var/drops = 0

/datum/unit_test/throw_stack_from_pile/proc/count_drop()
	SIGNAL_HANDLER
	drops++

/datum/unit_test/throw_stack_from_pile/Run()
	var/mob/living/carbon/human/consistent/thrower = EASY_ALLOCATE()
	var/obj/item/stack/sheet/mineral/snow/snow = EASY_ALLOCATE()
	thrower.put_in_active_hand(snow)
	RegisterSignal(snow, COMSIG_ITEM_POST_UNEQUIP, PROC_REF(count_drop))
	var/obj/item/stack/sheet/mineral/snow/pile = EASY_ALLOCATE()
	var/turf/destination = get_step(run_loc_floor_bottom_left, EAST)
	thrower.throw_item(destination)
	TEST_ASSERT_EQUAL(drops, 1, "A throw must only drop the held item once.")
	TEST_ASSERT_EQUAL(pile.amount, 1, "The thrown snow merged before leaving the thrower's tile.")
	TEST_ASSERT(!QDELETED(snow) && (snow.throwing || snow.loc == destination), "The snow did not leave the thrower's tile.")

/datum/unit_test/blank_photo_scan/Run()
	var/obj/item/modular_computer/pda/crew/assistant/pda = EASY_ALLOCATE()
	var/obj/item/photo/blank = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/user = EASY_ALLOCATE()
	TEST_ASSERT_EQUAL(pda.photo_act(user, blank), ITEM_INTERACT_BLOCKING, "A blank print should not create a file.")

/datum/unit_test/mood_area_reentry/Run()
	var/mob/living/carbon/human/consistent/passenger = EASY_ALLOCATE()
	var/area/current = get_area(passenger)
	SEND_SIGNAL(passenger, COMSIG_ENTER_AREA, current)
	SEND_SIGNAL(passenger, COMSIG_ENTER_AREA, current)
	SEND_SIGNAL(current, COMSIG_AREA_BEAUTY_UPDATED)

/// Joining a dismantled network to an intact one before SSair runs must preserve both gas shares.
/datum/unit_test/pipe_rebuild_bridge/Run()
	var/turf/start = run_loc_floor_bottom_left
	var/turf/middle = get_step(start, NORTH)
	var/obj/machinery/atmospherics/pipe/smart/first = allocate(/obj/machinery/atmospherics/pipe/smart, start)
	var/obj/machinery/atmospherics/pipe/smart/last = allocate(/obj/machinery/atmospherics/pipe/smart, get_step(middle, NORTH))
	first.on_construction()
	last.on_construction()
	while(length(SSair.rebuild_queue) || length(SSair.expansion_queue))
		SSair.process_rebuilds()
	first.parent.air.moles[/datum/gas/oxygen] = 3
	last.parent.air.moles[/datum/gas/oxygen] = 7
	first.destroy_network()
	var/obj/machinery/atmospherics/pipe/smart/bridge = allocate(/obj/machinery/atmospherics/pipe/smart, middle)
	bridge.on_construction()
	while(length(SSair.rebuild_queue) || length(SSair.expansion_queue))
		SSair.process_rebuilds()
	TEST_ASSERT_EQUAL(first.parent, last.parent, "The two sides did not reconnect.")
	TEST_ASSERT_EQUAL(first.parent, bridge.parent, "The bridge is on a different network.")
	TEST_ASSERT_EQUAL(length(first.parent.members), 3, "The network should contain each pipe once.")
	TEST_ASSERT_EQUAL(first.parent.air.volume, first.volume + bridge.volume + last.volume, "Rebuilding changed the pipe volume.")
	TEST_ASSERT_EQUAL(first.parent.air.total_moles(), 10, "Rebuilding changed the amount of gas.")

/datum/unit_test/hand_tele_destination/Run()
	var/obj/item/hand_tele/remote = EASY_ALLOCATE()
	var/obj/machinery/computer/teleporter/first = EASY_ALLOCATE()
	var/obj/machinery/computer/teleporter/second = allocate(/obj/machinery/computer/teleporter, get_step(run_loc_floor_bottom_left, NORTH))
	remote.remember_destination(first)
	remote.remember_destination(second)
	remote.remember_destination(first)
	remote.remember_destination("portal_location_dangerous")
	remote.remember_destination(first)
	SEND_SIGNAL(second, COMSIG_TELEPORTER_NEW_TARGET)
	TEST_ASSERT(IS_WEAKREF_OF(first, remote.last_portal_location), "The old console cleared the new destination.")
	SEND_SIGNAL(first, COMSIG_TELEPORTER_NEW_TARGET)
	TEST_ASSERT_NULL(remote.last_portal_location, "Changing the selected console did not clear the destination.")

/datum/unit_test/pipe_loop_ports/Run()
	var/obj/machinery/atmospherics/components/trinary/filter/filter = EASY_ALLOCATE()
	var/datum/pipeline/old = new
	var/datum/pipeline/replacement = new
	var/datum/pipeline/separate = new
	filter.parents = list(old, separate, old)
	filter.replace_pipenet(old, replacement)
	TEST_ASSERT_EQUAL(filter.parents[1], replacement, "The first port was not transferred.")
	TEST_ASSERT_EQUAL(filter.parents[2], separate, "An unrelated port was changed.")
	TEST_ASSERT_EQUAL(filter.parents[3], replacement, "The second port on the loop was left on the old network.")
	filter.parents = new/list(3)
	qdel(old)
	qdel(replacement)
	qdel(separate)

/// A reprogrammed pipe may reach a live network before its previous machine port is rebuilt.
/datum/unit_test/pipe_pending_port/Run()
	var/obj/machinery/atmospherics/pipe/smart/pipe = EASY_ALLOCATE()
	var/obj/machinery/atmospherics/components/binary/volume_pump/pump = allocate(/obj/machinery/atmospherics/components/binary/volume_pump, get_step(run_loc_floor_bottom_left, NORTH))
	pipe.nodes[1] = pump
	pump.nodes[1] = pipe
	var/datum/pipeline/network = pipe.get_rebuild_target()
	network.build_pipeline_blocking(pipe)
	pump.nullify_pipenet(network)
	network.update = FALSE
	pump.add_member(pipe)
	TEST_ASSERT_EQUAL(pump.parents[1], network, "The pump did not rejoin the pipe.")
	TEST_ASSERT(pump.airs[1] in network.other_airs, "The pump's air was left out of the network.")
	TEST_ASSERT(network.update, "The network was not scheduled to reconcile.")

/// An eye can switch from the carried item to the floor inside the item's movement signal.
/datum/unit_test/detach_moving_eye
	var/datum/component/connect_containers/tracker
	var/carrier_moves = 0
	var/obj/item/replacement

/datum/unit_test/detach_moving_eye/proc/detach()
	SIGNAL_HANDLER
	if(replacement)
		tracker.set_tracked(replacement)
		return
	QDEL_NULL(tracker)

/datum/unit_test/detach_moving_eye/proc/on_carrier_move()
	SIGNAL_HANDLER
	carrier_moves++

/datum/unit_test/detach_moving_eye/Run()
	var/obj/structure/closet/carrier = EASY_ALLOCATE()
	var/obj/item/wrench/eye = allocate(/obj/item/wrench, carrier)
	RegisterSignal(eye, COMSIG_MOVABLE_MOVED, PROC_REF(detach))
	tracker = AddComponent(/datum/component/connect_containers, eye, list(COMSIG_MOVABLE_MOVED = PROC_REF(on_carrier_move)))
	eye.forceMove(run_loc_floor_bottom_left)
	carrier.forceMove(get_step(run_loc_floor_bottom_left, NORTH))
	TEST_ASSERT_EQUAL(carrier_moves, 0, "The old carrier can still move a detached camera.")
	eye.forceMove(carrier)
	tracker = AddComponent(/datum/component/connect_containers, eye, list(COMSIG_MOVABLE_MOVED = PROC_REF(on_carrier_move)))
	carrier.forceMove(run_loc_floor_bottom_left)
	TEST_ASSERT_EQUAL(carrier_moves, 1, "Picking up the camera should restore exactly one listener.")
	replacement = allocate(/obj/item/wrench, run_loc_floor_bottom_left)
	var/obj/structure/closet/other = EASY_ALLOCATE()
	eye.forceMove(other)
	other.forceMove(get_step(run_loc_floor_bottom_left, NORTH))
	TEST_ASSERT_EQUAL(carrier_moves, 1, "The old eye subscribed to its new carrier after the camera switched.")
	QDEL_NULL(tracker)

/// Joining a network while SSair is paused must keep its unvisited connections.
/datum/unit_test/pipe_interrupted_expansion/Run()
	var/turf/start = run_loc_floor_bottom_left
	var/obj/machinery/atmospherics/pipe/smart/first = allocate(/obj/machinery/atmospherics/pipe/smart, start)
	var/obj/machinery/atmospherics/pipe/smart/second = allocate(/obj/machinery/atmospherics/pipe/smart, get_step(start, NORTH))
	var/obj/machinery/atmospherics/components/unary/vent_scrubber/vent = allocate(/obj/machinery/atmospherics/components/unary/vent_scrubber, get_step(start, EAST))
	var/datum/pipeline/live = second.get_rebuild_target()
	live.build_pipeline_blocking(second)
	first.nodes[2] = second
	second.nodes[1] = first
	first.nodes[1] = vent
	vent.nodes[1] = first
	var/datum/pipeline/pending = first.get_rebuild_target()
	pending.build_pipeline(first)
	second.add_member(first)
	while(length(SSair.rebuild_queue) || length(SSair.expansion_queue))
		SSair.process_rebuilds()
	TEST_ASSERT(!QDELETED(live) && first.parent == live, "A stale rebuild replaced the live network.")
	TEST_ASSERT_EQUAL(vent.parents[1], live, "The remaining vent was not connected.")
	TEST_ASSERT(!live.building, "The joined network did not finish rebuilding.")

/// Death can scatter the organs before the brain finishes its life tick.
/datum/unit_test/brain_death_gib/Run()
	var/mob/living/carbon/human/consistent/patient = EASY_ALLOCATE()
	TEST_ASSERT(patient.add_quirk(/datum/quirk/canine_aspect), "Could not add Canidae Traits.")
	var/list/organs = patient.organs.Copy()
	var/list/limbs = patient.bodyparts.Copy()
	var/obj/item/organ/brain/brain = patient.get_organ_slot(ORGAN_SLOT_BRAIN)
	RegisterSignal(patient, COMSIG_ATOM_EXPLODE, PROC_REF(cancel_blast))
	patient.dna.add_mutation(/datum/mutation/martyrdom, "TEST")
	TEST_ASSERT(patient.dna.check_mutation(/datum/mutation/martyrdom), "Could not apply Internal Martyrdom.")
	brain.damage = BRAIN_DAMAGE_DEATH
	brain.on_life(0)
	TEST_ASSERT(QDELETED(patient), "Brain death should have triggered gibbing.")
	TEST_ASSERT(QDELETED(brain), "Martyrdom should have destroyed the brain during its life tick.")
	QDEL_LIST(organs)
	QDEL_LIST(limbs)

/// Keep the mutation's blast out of neighboring tests.
/datum/unit_test/brain_death_gib/proc/cancel_blast()
	SIGNAL_HANDLER
	return COMSIG_CANCEL_EXPLOSION

/datum/unit_test/aspect_tongue_removal/Run()
	var/mob/living/carbon/human/consistent/patient = EASY_ALLOCATE()
	var/list/tongues = list(
		/datum/quirk/canine_aspect = /obj/item/organ/tongue/dog,
		/datum/quirk/feline_aspect = /obj/item/organ/tongue/cat,
		/datum/quirk/avian_aspect = /obj/item/organ/tongue/avian,
	)
	for(var/quirk_type, expected_tongue in tongues)
		TEST_ASSERT(patient.add_quirk(quirk_type), "Could not add [quirk_type].")
		var/obj/item/organ/tongue/tongue = patient.get_organ_slot(ORGAN_SLOT_TONGUE)
		TEST_ASSERT_EQUAL(tongue?.type, expected_tongue, "The quirk should install its own tongue.")
		tongue.liked_foodtypes = FRUIT
		TEST_ASSERT(patient.remove_quirk(quirk_type), "Could not remove [quirk_type].")
		tongue = patient.get_organ_slot(ORGAN_SLOT_TONGUE)
		TEST_ASSERT_EQUAL(tongue.type, patient.dna.species.mutanttongue, "The species tongue should return.")
		TEST_ASSERT_EQUAL(tongue.liked_foodtypes, FRUIT, "Replacing the tongue lost the food preference.")
	TEST_ASSERT(patient.add_quirk(/datum/quirk/canine_aspect), "Could not add Canidae Traits before surgery.")
	var/obj/item/organ/tongue/removed = patient.get_organ_slot(ORGAN_SLOT_TONGUE)
	removed.Remove(patient, special = TRUE)
	TEST_ASSERT(patient.remove_quirk(/datum/quirk/canine_aspect), "Could not remove Canidae Traits after surgery.")
	TEST_ASSERT_NULL(patient.get_organ_slot(ORGAN_SLOT_TONGUE), "Removing a quirk should not regrow a missing tongue.")
	qdel(removed)
