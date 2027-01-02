/// Air and escape actions belong to one stay. Movement, deletion and release must all end it.
/datum/unit_test/tums_guest_lifecycle/Run()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human/consistent)
	var/mob/living/carbon/human/first = allocate(/mob/living/carbon/human/consistent)
	var/mob/living/carbon/human/second = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/belly_function/belly = allocate(/obj/item/belly_function, host)
	belly.endo_size = 1000
	belly.do_nom(first, host)
	belly.endo_size = 500
	belly.do_nom(second, host)
	TEST_ASSERT_EQUAL(belly.guest_size_total(), 1500, "Both guests must contribute to fullness.")
	var/datum/action/item_action/belly_menu/escape/escape = belly.escape_helpers[first]
	var/datum/action/item_action/belly_menu/escape/other_escape = belly.escape_helpers[second]
	var/datum/gas_mixture/first_air = escape.breath_template
	var/datum/gas_mixture/second_air = other_escape.breath_template
	TEST_ASSERT_NOTEQUAL(first_air, second_air, "Guests must have independent air supplies.")
	TEST_ASSERT_EQUAL(escape?.owner, first, "A new guest needs their own escape button.")
	var/datum/gas_mixture/breath = belly.handle_internal_lifeform(first, BREATH_VOLUME)
	TEST_ASSERT(breath?.moles[/datum/gas/oxygen] > 0, "A human guest needs oxygen.")
	var/obj/item/organ/lungs/lungs = first.get_organ_slot(ORGAN_SLOT_LUNGS)
	TEST_ASSERT(breath.get_breath_partial_pressure(breath.moles[/datum/gas/oxygen]) >= lungs.safe_oxygen_min, "The human breath is below the oxygen minimum.")
	TEST_ASSERT(lungs.check_breath(breath, first), "A human guest must be able to breathe the supplied air.")
	var/datum/gas_mixture/next_breath = belly.handle_internal_lifeform(first, BREATH_VOLUME)
	TEST_ASSERT(next_breath?.moles[/datum/gas/oxygen] > 0, "Each breath must be independent of earlier breaths.")
	TEST_ASSERT_NULL(belly.handle_internal_lifeform(first, 0), "No air should be supplied for a zero request.")

	var/turf/destination = get_step(run_loc_floor_bottom_left, EAST)
	first.forceMove(destination)
	belly.free_target(first)
	TEST_ASSERT_EQUAL(first.loc, destination, "A stale release must not move a guest who already left.")
	TEST_ASSERT(QDELETED(escape) && !(escape in first.actions), "External movement left a stale escape action.")
	TEST_ASSERT_EQUAL(belly.guest_size_total(), belly.endo_size, "External movement must remove only the departing guest.")
	TEST_ASSERT(QDELETED(first_air), "The departing guest left a breath template behind.")
	TEST_ASSERT(belly.do_nom(first, host), "The guest could not return for the admin move.")
	escape = belly.escape_helpers[first]
	first.abstract_move(destination)
	TEST_ASSERT(QDELETED(escape) && !belly.escape_helpers[first], "An admin jump left a stale guest.")
	TEST_ASSERT(!QDELETED(second_air) && other_escape.owner == second, "The second guest lost their air or escape action.")
	qdel(second)
	TEST_ASSERT(QDELETED(other_escape) && QDELETED(second_air), "Guest deletion left an action or air supply behind.")
	TEST_ASSERT_NULL(belly.escape_helpers, "The last guest left an action behind.")
	TEST_ASSERT_EQUAL(belly.guest_size_total(), 0, "The last guest left phantom fullness.")

/// A missing escape button cannot strand a guest. Normal escape is available even when restrained.
/datum/unit_test/tums_guest_safety/Run()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human/consistent)
	var/mob/living/carbon/human/guest = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/belly_function/belly = allocate(/obj/item/belly_function, host)
	belly.do_nom(guest, host)
	belly.do_nom(guest, host)
	TEST_ASSERT_EQUAL(length(belly.escape_helpers), 1, "The same guest cannot enter twice.")
	var/datum/action/item_action/belly_menu/escape/escape = belly.escape_helpers[guest]
	var/datum/gas_mixture/breath_template = escape.breath_template
	qdel(escape)
	TEST_ASSERT(QDELETED(breath_template), "Deleting the escape button must also release its air supply.")
	TEST_ASSERT_EQUAL(guest.loc, host.loc, "Deleting the escape button must release its guest.")
	TEST_ASSERT_NULL(belly.escape_helpers, "Deleting a button left it tracked.")

	belly.do_nom(guest, host)
	escape = belly.escape_helpers[guest]
	breath_template = escape.breath_template
	escape.Remove(guest)
	TEST_ASSERT_EQUAL(guest.loc, host.loc, "Removing the escape button must release its guest.")
	TEST_ASSERT(QDELETED(escape) && QDELETED(breath_template), "Manual removal leaked the action or breath template.")

	belly.do_nom(guest, host)
	escape = belly.escape_helpers[guest]
	ADD_TRAIT(guest, TRAIT_HANDS_BLOCKED, TRAIT_SOURCE_UNIT_TESTS)
	escape.Trigger(guest, TRIGGER_SECONDARY_ACTION)
	REMOVE_TRAIT(guest, TRAIT_HANDS_BLOCKED, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT_EQUAL(guest.loc, host.loc, "A restrained guest must still be able to leave.")
	TEST_ASSERT(QDELETED(escape), "Escaping must delete the button.")

	// Bulk release must process every entry even though each exit updates the same map.
	var/turf/other_tile = get_step(host.loc, EAST)
	var/mob/living/carbon/human/other = allocate(/mob/living/carbon/human/consistent, other_tile)
	belly.do_nom(guest, host)
	belly.do_nom(other, host)
	TEST_ASSERT(!belly.owns_guest_action(escape), "A previous stay still controls the current guest.")
	belly.release_guests()
	TEST_ASSERT(guest.loc == host.loc && other.loc == host.loc, "Bulk release skipped a guest.")
	TEST_ASSERT_NULL(belly.escape_helpers, "Bulk release left an escape action behind.")

	// If neither host nor helper is on a turf, each guest returns to their own entry tile.
	other.forceMove(other_tile)
	belly.do_nom(guest, host)
	belly.do_nom(other, host)
	host.moveToNullspace()
	qdel(belly)
	TEST_ASSERT(!QDELETED(guest) && guest.loc == run_loc_floor_bottom_left, "The first guest lost their return location.")
	TEST_ASSERT(!QDELETED(other) && other.loc == other_tile, "The second guest lost their return location.")
	host.forceMove(run_loc_floor_bottom_left)

/// Adaptations can keep the oxygen callback after switching the required gas.
/datum/unit_test/tums_guest_air/Run()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/belly_function/belly = allocate(/obj/item/belly_function, host)
	var/list/adaptations = list(
		/datum/quirk/item_quirk/breather/plasma_breather = /datum/gas/plasma,
		/datum/quirk/item_quirk/breather/nitrogen_breather = /datum/gas/nitrogen,
		/datum/quirk/item_quirk/breather/water_breather = /datum/gas/water_vapor,
	)
	for(var/quirk_type, gas_type in adaptations)
		var/mob/living/carbon/human/guest = allocate(/mob/living/carbon/human/consistent)
		var/obj/item/organ/lungs/lungs = guest.get_organ_slot(ORGAN_SLOT_LUNGS)
		var/datum/quirk/item_quirk/breather/adaptation = allocate(quirk_type)
		adaptation.quirk_holder = guest
		adaptation.add_adaptation()
		adaptation.quirk_holder = null
		belly.do_nom(guest, host)
		var/datum/gas_mixture/breath = belly.handle_internal_lifeform(guest, BREATH_VOLUME)
		var/pressure = breath.get_breath_partial_pressure(breath.moles[gas_type])
		if(gas_type == /datum/gas/plasma)
			TEST_ASSERT(pressure >= lungs.safe_plasma_min && pressure <= lungs.safe_plasma_max, "The supplied plasma partial pressure must be safe.")
		else if(gas_type == /datum/gas/nitrogen)
			TEST_ASSERT(pressure >= lungs.safe_nitro_min, "The supplied nitrogen partial pressure must be sufficient.")
		else
			TEST_ASSERT(pressure >= lungs.safe_water_level, "The supplied vapor partial pressure must be sufficient.")
		TEST_ASSERT(!breath.moles[/datum/gas/oxygen], "[quirk_type] received the old oxygen supply.")
		TEST_ASSERT(lungs.check_breath(breath, guest), "[quirk_type] failed to breathe the supplied mixture.")
		belly.free_target(guest)

/// A quirk can be added without a client, transferred while invisible and then removed for good.
/datum/unit_test/tums_quirk_lifecycle/Run()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human/consistent)
	var/mob/living/carbon/human/other = allocate(/mob/living/carbon/human/consistent)
	var/mob/living/carbon/human/guest = allocate(/mob/living/carbon/human/consistent)
	var/datum/quirk/belly/quirk = allocate(/datum/quirk/belly)
	quirk.add_to_holder(host)
	var/obj/item/belly_function/belly = quirk.the_bwelly
	TEST_ASSERT_EQUAL(belly?.lastuser, host, "A clientless quirk must initialize without a login callback.")
	var/datum/action/item_action/belly_menu/access/access = locate() in belly.actions
	TEST_ASSERT_EQUAL(access?.owner, host, "The action must be granted even at zero sprite size.")
	belly.do_nom(guest, host)
	quirk.remove_from_current_holder(quirk_transfer = TRUE)
	TEST_ASSERT_EQUAL(guest.loc, host.loc, "Guests must leave before the helper is detached.")
	TEST_ASSERT_NULL(access.owner, "The former host kept the action.")
	TEST_ASSERT_NULL(belly.lastuser, "The former host stayed registered.")
	quirk.add_to_holder(other, quirk_transfer = TRUE)
	TEST_ASSERT_EQUAL(access.owner, other, "The new host must receive the original helper's action.")
	belly.do_nom(guest, other)
	qdel(quirk)
	TEST_ASSERT(!QDELETED(guest) && guest.loc == other.loc, "Removing a quirk must release its guest alive.")
	TEST_ASSERT(QDELETED(belly) && QDELETED(access), "Quirk removal left its helper or action behind.")

/// A disabled movement category must not accumulate sound debt or play a stale sound after shrinking.
/datum/unit_test/tums_sounds/Run()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/belly_function/belly = allocate(/obj/item/belly_function, host)
	belly.total_fullness = 10
	belly.stuffed_temp = 8
	belly.allow_sound_move_creaks = FALSE
	belly.allow_sound_move_sloshes = FALSE
	belly.on_step()
	TEST_ASSERT_EQUAL(belly.move_creak_cooldown, initial(belly.move_creak_cooldown), "Muted steps charged a creak.")
	TEST_ASSERT_EQUAL(belly.move_slosh_cooldown, initial(belly.move_slosh_cooldown), "Muted steps charged a slosh.")
	belly.allow_sound_move_creaks = TRUE
	belly.allow_sound_move_sloshes = TRUE
	belly.on_step()
	TEST_ASSERT(belly.move_creak_cooldown < initial(belly.move_creak_cooldown), "Full steps must charge creaks.")
	TEST_ASSERT(belly.move_slosh_cooldown < initial(belly.move_slosh_cooldown), "Stuffed steps must charge sloshes.")
	belly.move_creak_cooldown = -1
	belly.move_slosh_cooldown = -1
	belly.sizemod_nutrition = 0
	belly.belly_process(1)
	TEST_ASSERT_EQUAL(belly.move_creak_cooldown, initial(belly.move_creak_cooldown), "An empty belly retained a pending creak.")
	TEST_ASSERT_EQUAL(belly.move_slosh_cooldown, initial(belly.move_slosh_cooldown), "An empty belly retained a pending slosh.")

	belly.base_size_stuffed = 3000
	belly.sizemod = 0
	belly.sizemod_audio = 0
	belly.belly_process(1)
	TEST_ASSERT_EQUAL(belly.total_fullness, 0, "A zero sound multiplier left the linear fullness contribution.")
	TEST_ASSERT_EQUAL(belly.stuffed_temp, 0, "A zero sound multiplier left the linear stuffed contribution.")

/// An unchanged size should reuse the sprite until the appearance inputs actually change.
/datum/unit_test/tums_sprite_inputs/Run()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/belly_function/belly = allocate(/obj/item/belly_function, host)
	belly.apply_to_user(host)
	belly.sizemod_nutrition = 0
	belly.base_size_cosmetic = 20
	belly.belly_process(0)
	TEST_ASSERT_EQUAL(belly.last_size, 1, "A radius of about 0.88 rounds to sprite one.")
	var/datum/character_viewer/viewer = allocate(/datum/character_viewer, BELLY_CHOICE(16), list())
	viewer.set_eye(host)
	var/previous = shown_sprite(viewer, host)
	belly.belly_process(1)
	var/datum/component/character_visibility/character = host.GetComponent(/datum/component/character_visibility)
	TEST_ASSERT(!character.queued, "An unchanged tick asked for the sprite to be drawn again.")
	belly.color = "#123456"
	belly.belly_process(1)
	TEST_ASSERT_NOTEQUAL(previous, shown_sprite(viewer, host), "Changing the color left the same sprite.")
	TEST_ASSERT_EQUAL(belly.draw_color, "#123456", "The base color was ignored.")
	previous = shown_sprite(viewer, host)
	belly.layer_mode = "Beneath Undersuit"
	belly.belly_process(1)
	TEST_ASSERT_NOTEQUAL(previous, shown_sprite(viewer, host), "Changing layers left the same sprite.")
	previous = shown_sprite(viewer, host)
	belly.use_skintone = TRUE
	belly.belly_process(1)
	TEST_ASSERT_NOTEQUAL(previous, shown_sprite(viewer, host), "Switching sprite sheets left the same sprite.")
	var/obj/item/clothing/under/uniform = allocate(/obj/item/clothing/under/color/grey)
	TEST_ASSERT(host.equip_to_slot_if_possible(uniform, ITEM_SLOT_ICLOTHING), "Could not equip the test uniform.")
	belly.color_with_uniform = TRUE
	belly.belly_process(1)
	TEST_ASSERT_EQUAL(belly.draw_color, uniform.greyscale_colors, "The uniform color was ignored.")
	previous = shown_sprite(viewer, host)
	uniform.set_greyscale("#2255aa")
	belly.belly_process(1)
	TEST_ASSERT_NOTEQUAL(previous, shown_sprite(viewer, host), "Changing the uniform color left the same sprite.")
	TEST_ASSERT_EQUAL(belly.draw_color, "#2255aa", "The previous garment color persisted.")
	belly.hide_with_uniform = TRUE
	belly.belly_process(1)
	TEST_ASSERT_NULL(shown_sprite(viewer, host), "A chest-covering uniform left the sprite visible.")
	belly.hide_with_uniform = FALSE
	belly.belly_process(1)
	TEST_ASSERT_NOTNULL(shown_sprite(viewer, host), "The sprite did not reappear after unhiding.")
	belly.sizemod = 0
	belly.belly_process(1)
	TEST_ASSERT_EQUAL(belly.last_size, 0, "A zero multiplier must clear the sprite.")
	TEST_ASSERT_NULL(shown_sprite(viewer, host), "The previous sprite remained visible.")
	belly.remove_from_user(host)

	// A garment can reuse the same generated icon after changing its pixels.
	uniform.greyscale_colors = null
	uniform.species_clothing_color_coords = list(list(1, 1))
	uniform.worn_icon = 'icons/blanks/32x32.dmi'
	uniform.worn_icon_state = "nothing"
	belly.uniform_color(uniform)
	uniform.worn_icon_state = "missing"
	TEST_ASSERT_NULL(belly.uniform_color(uniform), "A nonexistent state sampled another sprite.")
	var/icon/canvas = icon(uniform.worn_icon, "nothing")
	uniform.icon_state = ""
	uniform.worn_icon_state = ""
	canvas.DrawBox("#ff0000", 1, 1, 32, 32)
	uniform.worn_icon = canvas
	TEST_ASSERT_EQUAL(belly.uniform_color(uniform), canvas.GetPixel(1, 1), "The first generated color was lost.")
	canvas.DrawBox("#00ff00", 1, 1, 32, 32)
	uniform.worn_icon = canvas
	TEST_ASSERT_EQUAL(belly.uniform_color(uniform), canvas.GetPixel(1, 1), "A generated uniform reused a stale pixel.")

/// Returns the front sprite this player is shown, without what's drawn over it. Null for none.
/datum/unit_test/tums_sprite_inputs/proc/shown_sprite(datum/character_viewer/viewer, mob/living/carbon/human/host)
	var/list/shown = viewer.belly_on(host)
	if(!length(shown))
		return null
	var/image/front = shown[1]
	return front.overlays[length(front.overlays)]

/// Replace only the interactive alert. Exercise the gameplay checks on both sides of the prompt.
/obj/item/belly_function/tums_query_test
	/// Scripted response
	var/answer = "Yes"
	/// Destination if the participant moves during the prompt
	var/turf/move_to
	/// Switch characters before returning the answer
	var/change_slot = FALSE
	/// Incapacitate the host while the guest responds
	var/incapacitate_host = FALSE
	/// Participants asked in order
	var/list/prompted = list()

/// Let go of everyone we asked, so a deleted participant isn't kept referenced.
/obj/item/belly_function/tums_query_test/Destroy(force)
	prompted = null
	return ..()

/obj/item/belly_function/tums_query_test/ask_nom(mob/participant, question)
	prompted += participant
	if(move_to)
		participant.forceMove(move_to)
	if(change_slot)
		participant.mock_client.prefs.default_slot++
	if(incapacitate_host && participant != lastuser)
		ADD_TRAIT(lastuser, TRAIT_INCAPACITATED, TRAIT_SOURCE_UNIT_TESTS)
	return answer

/// Exercise automatic and prompted consent with in-memory character preferences.
/datum/unit_test/tums_consent
	parent_type = /datum/unit_test/mock_player_preferences

/datum/unit_test/tums_consent/Run()
	if(CONFIG_GET(flag/disable_erp_preferences) || CONFIG_GET(flag/disable_tums_preferences))
		TEST_NOTICE(src, "Tums preferences disabled by configuration.")
		return
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human/consistent)
	var/mob/living/carbon/human/guest = allocate(/mob/living/carbon/human/consistent)
	for(var/mob/living/carbon/human/participant as anything in list(host, guest))
		var/datum/preferences/prefs = create_preferences(participant)
		prefs.write_preference(GLOB.preference_entries[/datum/preference/toggle/master_erp_preferences], TRUE)
		prefs.write_preference(GLOB.preference_entries[/datum/preference/toggle/erp/belly_master], TRUE)
	var/datum/quirk/belly/quirk = allocate(/datum/quirk/belly)
	var/datum/preferences/host_prefs = host.mock_client.prefs
	var/datum/preferences/guest_prefs = guest.mock_client.prefs
	host_prefs.all_quirks |= quirk.name
	host_prefs.write_preference(GLOB.preference_entries[/datum/preference/choiced/erp_bellyquirk_pred_pref], "Always")
	host_prefs.write_preference(GLOB.preference_entries[/datum/preference/choiced/erp_bellyquirk_layer_mode], "Beneath Undersuit")
	quirk.add_to_holder(host, client_source = host.mock_client)
	var/obj/item/belly_function/belly = quirk.the_bwelly
	belly.update_belly_sprite(host, 1)
	var/datum/character_viewer/viewer = allocate(/datum/character_viewer, BELLY_CHOICE(1), list())
	viewer.set_eye(host)
	var/image/front = viewer.belly_on(host)[1]
	TEST_ASSERT_EQUAL(front.layer, -BODY_ADJ_LAYER, "The saved layer did not reach the first sprite.")
	guest_prefs.write_preference(GLOB.preference_entries[/datum/preference/choiced/erp_vore_prey_pref], "Never")
	belly.try_nom(guest, host)
	TEST_ASSERT_EQUAL(guest.loc, host.loc, "Never must refuse the interaction.")
	guest_prefs.write_preference(GLOB.preference_entries[/datum/preference/choiced/erp_vore_prey_pref], "Always")
	guest_prefs.write_preference(GLOB.preference_entries[/datum/preference/toggle/erp/belly_master], FALSE)
	belly.try_nom(guest, host)
	TEST_ASSERT_EQUAL(guest.loc, host.loc, "A cached Always must respect the master opt-out.")
	guest_prefs.write_preference(GLOB.preference_entries[/datum/preference/toggle/erp/belly_master], TRUE)
	guest.forceMove(run_loc_floor_top_right)
	belly.try_nom(guest, host)
	TEST_ASSERT_EQUAL(guest.loc, run_loc_floor_top_right, "A remote guest must not be moved.")
	guest.forceMove(host.loc)
	ADD_TRAIT(guest, TRAIT_INCAPACITATED, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT(!belly.try_nom(guest, host), "An incapacitated guest cannot participate.")
	REMOVE_TRAIT(guest, TRAIT_INCAPACITATED, TRAIT_SOURCE_UNIT_TESTS)
	belly.try_nom(guest, host)
	TEST_ASSERT_EQUAL(guest.loc, belly, "Two adjacent, opted-in participants should succeed.")
	SEND_SIGNAL(guest, COMSIG_MOB_LOGIN)
	SEND_SIGNAL(host, COMSIG_MOB_LOGIN)
	TEST_ASSERT_EQUAL(guest.loc, belly, "An opted-in reconnect should preserve the existing stay.")
	guest_prefs.write_preference(GLOB.preference_entries[/datum/preference/choiced/erp_vore_prey_pref], "Never")
	SEND_SIGNAL(guest, COMSIG_MOB_LOGIN)
	TEST_ASSERT_EQUAL(guest.loc, host.loc, "A reconnect after changing to Never must end the stay.")
	guest_prefs.write_preference(GLOB.preference_entries[/datum/preference/choiced/erp_vore_prey_pref], "Always")
	var/datum/client_interface/replacement = allocate(/datum/client_interface)
	for(var/mob/living/carbon/human/participant as anything in list(guest, host))
		TEST_ASSERT(belly.try_nom(guest, host), "Could not stage an occupied body change.")
		var/datum/client_interface/original = participant.mock_client
		replacement.mob = participant
		replacement.prefs = original.prefs
		participant.mock_client = replacement
		SEND_SIGNAL(participant, COMSIG_MOB_LOGIN)
		participant.mock_client = original
		replacement.mob = null
		replacement.prefs = null
		TEST_ASSERT_EQUAL(guest.loc, host.loc, "A replacement player inherited another player's consent.")
	TEST_ASSERT(belly.try_nom(guest, host), "Could not stage the host opt-out.")
	host_prefs.write_preference(GLOB.preference_entries[/datum/preference/toggle/erp/belly_master], FALSE)
	quirk.process(1)
	TEST_ASSERT_EQUAL(guest.loc, host.loc, "Host opt-out must release every guest.")
	TEST_ASSERT_NULL(belly.lastuser, "Host opt-out must suspend the helper.")
	host_prefs.write_preference(GLOB.preference_entries[/datum/preference/toggle/erp/belly_master], TRUE)
	quirk.process(1)
	TEST_ASSERT_EQUAL(belly.lastuser, host, "Opting back in should resume the helper.")

	// Use a scripted prompt in place of the real client dialog, keeping the same owner and preferences.
	qdel(belly)
	var/obj/item/belly_function/tums_query_test/prompt = allocate(/obj/item/belly_function/tums_query_test, host)
	quirk.the_bwelly = prompt
	prompt.apply_to_user(host)
	guest_prefs.write_preference(GLOB.preference_entries[/datum/preference/choiced/erp_vore_prey_pref], "Query")
	prompt.answer = "No"
	var/datum/component/interactable/requester = host.GetComponent(/datum/component/interactable)
	var/datum/component/interactable/recipient = guest.GetComponent(/datum/component/interactable)
	var/datum/tgui/menu = allocate(/datum/tgui, host, recipient, "InteractionPanel")
	var/list/request = list("interaction" = "Vore")
	requester.nom_pending = TRUE
	recipient.ui_act("interact", request, menu)
	TEST_ASSERT_EQUAL(length(prompt.prompted), 0, "A pending request opened another prompt.")
	requester.nom_pending = FALSE
	TEST_ASSERT(!recipient.ui_act("interact", request, menu), "A host denial still admitted a guest.")
	TEST_ASSERT(!requester.nom_pending && recipient.on_interaction_cooldown(requester), "A declined prompt must end the request and keep its cooldown.")
	recipient.ui_act("interact", request, menu)
	TEST_ASSERT_EQUAL(length(prompt.prompted), 1, "A host denial must not prompt the guest.")
	TEST_ASSERT_EQUAL(prompt.prompted[1], host, "The host must be asked first.")
	prompt.answer = "Yes"
	prompt.pred_mode = "Always"
	prompt.change_slot = TRUE
	var/slot = guest_prefs.default_slot
	TEST_ASSERT(!prompt.try_nom(guest, host), "A reply from another character slot was accepted.")
	guest_prefs.default_slot = slot
	prompt.change_slot = FALSE
	prompt.move_to = run_loc_floor_top_right
	TEST_ASSERT(!prompt.try_nom(guest, host), "A guest who moved away during the prompt was admitted.")
	TEST_ASSERT_EQUAL(guest.loc, run_loc_floor_top_right, "Prompt-time movement was undone.")
	prompt.move_to = null
	guest.forceMove(host.loc)
	prompt.pred_mode = "Query"
	prompt.incapacitate_host = TRUE
	TEST_ASSERT(!prompt.try_nom(guest, host), "A host incapacitated during the guest prompt completed the interaction.")
	TEST_ASSERT(host.incapacitated, "The fixture must incapacitate the host after the first prompt.")
	REMOVE_TRAIT(host, TRAIT_INCAPACITATED, TRAIT_SOURCE_UNIT_TESTS)
	prompt.incapacitate_host = FALSE
	prompt.prompted.Cut()
	TEST_ASSERT(prompt.try_nom(guest, host), "Two fresh affirmative answers should admit the guest.")
	TEST_ASSERT_EQUAL(length(prompt.prompted), 2, "Each participant must receive one prompt.")
	TEST_ASSERT_EQUAL(prompt.prompted[1], host, "The host prompt must come first.")
	TEST_ASSERT_EQUAL(prompt.prompted[2], guest, "The guest prompt must come second.")
	TEST_ASSERT_EQUAL(guest.loc, prompt, "The guest was not moved after mutual consent.")
	qdel(host)
	TEST_ASSERT(!QDELETED(guest) && guest.loc == run_loc_floor_bottom_left, "Deleting the host must leave the guest alive and free.")
