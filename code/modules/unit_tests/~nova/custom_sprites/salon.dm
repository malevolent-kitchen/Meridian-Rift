/// Drives application directly instead of sleeping in a timed action, and records awards.
/datum/custom_sprite_salon/test
	/// Achievement types emitted by successful test applications.
	var/list/awards = list()

/// Leaves application to the test, which completes it directly.
/datum/custom_sprite_salon/test/apply_proposal(token)
	return

/// Records the award instead of granting it.
/datum/custom_sprite_salon/test/award(mob/player, award_type)
	awards += award_type

/// The salon flow between two players: only the artist finishes, only the recipient approves the exact reviewed revision, and stale, replayed or out-of-reach actions do nothing.
/datum/unit_test/custom_sprite_salon
	/// Connected artist body used by consent and application checks.
	var/mob/living/carbon/human/consistent/artist
	/// Connected recipient body, including transplanted-part fixtures.
	var/mob/living/carbon/human/consistent/recipient
	/// Artist's held haircut tool.
	var/obj/item/scissors/scissors
	/// Artist's held tattoo tool.
	var/obj/item/tattoo_machine/machine

/// Puts a connected artist holding scissors and a tattoo machine next to a connected recipient with short hair.
/datum/unit_test/custom_sprite_salon/proc/setup_players(recipient_type = /mob/living/carbon/human/consistent)
	artist = allocate(/mob/living/carbon/human/consistent)
	recipient = allocate(recipient_type, locate(run_loc_floor_bottom_left.x + 1, run_loc_floor_bottom_left.y, run_loc_floor_bottom_left.z))
	artist.mock_client = new
	recipient.mock_client = new
	artist.ckey = "salontestartist"
	recipient.ckey = "salontestrecipient"
	artist.mock_client.ckey = artist.ckey
	recipient.mock_client.ckey = recipient.ckey
	scissors = allocate(/obj/item/scissors)
	machine = allocate(/obj/item/tattoo_machine)
	artist.put_in_active_hand(scissors)
	artist.put_in_inactive_hand(machine)
	recipient.set_hairstyle("Short Hair", update = TRUE)

/// Assertions stop a test early, so players are always released here rather than at the end of Run().
/datum/unit_test/custom_sprite_salon/Destroy()
	if(artist)
		GLOB.preferences_datums -= list(artist.ckey, recipient.ckey)
		teardown_players()
	return ..()

/// Ends every salon session, prompt and cooldown the players left, and disconnects them.
/datum/unit_test/custom_sprite_salon/proc/teardown_players()
	for(var/key in list(artist.ckey, recipient.ckey))
		for(var/datum/custom_sprite_salon/session as anything in custom_sprite_salon_sessions_for(key))
			qdel(session)
		qdel(GLOB.custom_sprite_salon_restorations[key])
		GLOB.custom_sprite_salon_prompts -= key
	GLOB.custom_sprite_salon_cooldowns.Cut()
	artist.ckey = null
	recipient.ckey = null

/// Paints a block of the hair editor's allowed area with a new colour, as a stroke from the window would.
/datum/unit_test/custom_sprite_salon/proc/paint(datum/custom_sprite_salon/session)
	var/datum/custom_sprite_editor/salon/editor = session.editor
	var/list/bounds = editor.workspace.draw_bounds["2"]
	var/list/points = list()
	// Paint a visible block from the middle of the allowed area, rather than an edge pixel hidden by masks.
	for(var/y in round((bounds[2] + bounds[4]) / 2) to bounds[4])
		for(var/x in round((bounds[1] + bounds[3]) / 2) - 2 to round((bounds[1] + bounds[3]) / 2) + 2)
			if(editor.workspace.is_point_allowed(x, y, "2"))
				points += list(list(x, y))
	var/color = "#[copytext(md5("[length(editor.workspace.undo_stack)]"), 1, 7)]"
	editor.workspace.update_palette(editor.workspace.palette | color)
	if(!length(points) || !editor.workspace.new_transaction(list("type" = "pencil", "layer" = 1, "dir" = "2", "color" = "[color]ff", "points" = points)))
		return FALSE
	editor.draft_changed()
	return TRUE

/// Paints one pixel a region owns on the tattoo canvas with a new color, as a stroke from the window would.
/datum/unit_test/custom_sprite_salon/proc/paint_region(datum/custom_sprite_salon/session, zone, direction = "2")
	var/datum/custom_sprite_editor/markings/canvas = session.editor
	var/list/point = custom_sprite_test_region_pixel(canvas, zone, direction)
	var/color = "#[copytext(md5("[zone][length(canvas.workspace.undo_stack)]"), 1, 7)]"
	canvas.workspace.update_palette(canvas.workspace.palette | color)
	if(!point || !canvas.workspace.new_transaction(list("type" = "pencil", "layer" = 1, "dir" = direction, "color" = "[color]ff", "points" = list(point))))
		return FALSE
	canvas.draft_changed()
	return TRUE

/datum/unit_test/custom_sprite_salon/Run()
	setup_players()
	TEST_ASSERT(!custom_sprite_salon_start_problem(scissors, artist, recipient, "hair"), "Adjacent distinct players with scissors must be able to start: [custom_sprite_salon_start_problem(scissors, artist, recipient, "hair")]")
	TEST_ASSERT(!custom_sprite_salon_start_problem(scissors, artist, artist, "hair"), "Working on yourself must be allowed.")
	TEST_ASSERT(!custom_sprite_salon_start_problem(machine, artist, recipient, "markings"), "An exposed body must be tattooable with a held tattoo machine.")
	var/datum/client_interface/recipient_client = recipient.mock_client
	recipient.mock_client = null
	TEST_ASSERT(custom_sprite_salon_start_problem(scissors, artist, recipient, "hair"), "A disconnected recipient must be rejected.")
	recipient.mock_client = recipient_client
	recipient.obscured_slots |= HIDEHAIR
	TEST_ASSERT(custom_sprite_salon_start_problem(scissors, artist, recipient, "hair"), "Covered hair must be rejected.")
	recipient.obscured_slots &= ~HIDEHAIR
	recipient.set_hairstyle("Bald", update = TRUE)
	TEST_ASSERT(!custom_sprite_salon_start_problem(scissors, artist, recipient, "hair"), "Custom hair must be allowed on bald heads.")
	recipient.set_hairstyle("Short Hair", update = TRUE)

	var/datum/custom_sprite_salon/test/session = new(scissors, artist, recipient, "hair", null)
	TEST_ASSERT(!(custom_sprite_salon_session(artist.ckey, "hair", recipient.ckey) != session || session.editor?.context != "salon"), "A salon session must own the artist's retained draft for this recipient.")
	TEST_ASSERT(session.propose(artist), "Unchanged submissions must not be proposed.")
	TEST_ASSERT(paint(session), "The salon editor rejected paint inside the hair bounds.")
	TEST_ASSERT(session.propose(recipient), "Only the artist may finish the work.")
	var/error = session.propose(artist)
	TEST_ASSERT(!(error || session.state != "awaiting approval" || !session.mirror || !GLOB.custom_sprite_salon_prompts[recipient.ckey]), "A changed draft must open the recipient's mirror: [error]")
	var/first_token = session.proposal["token"]
	paint(session)
	TEST_ASSERT(!(session.state != "drafting" || session.mirror || session.proposal), "Editing must withdraw the pending proposal.")
	TEST_ASSERT(session.propose(artist), "Repeated requests between the same players must honor the cooldown.")
	GLOB.custom_sprite_salon_cooldowns.Cut()
	session.propose(artist)
	var/token = session.proposal["token"]
	TEST_ASSERT(!(session.accept(recipient, first_token) || session.accept(artist, token)), "Stale tokens and other players must not approve.")
	session.mirror.ui_close(recipient)
	TEST_ASSERT(session.state == "drafting", "Closing the mirror must decline, never accept.")
	GLOB.custom_sprite_salon_cooldowns.Cut()
	session.propose(artist)
	token = session.proposal["token"]
	artist.forceMove(locate(run_loc_floor_bottom_left.x + 3, run_loc_floor_bottom_left.y, run_loc_floor_bottom_left.z))
	TEST_ASSERT(!(session.accept(recipient, token) || session.state != "drafting"), "Approval must recheck reachability.")
	artist.forceMove(run_loc_floor_bottom_left)
	GLOB.custom_sprite_salon_cooldowns.Cut()
	session.propose(artist)
	token = session.proposal["token"]
	TEST_ASSERT(!(!session.accept(recipient, token) || session.state != "applying"), "A valid approval must start the timed application.")
	artist.forceMove(locate(run_loc_floor_bottom_left.x + 3, run_loc_floor_bottom_left.y, run_loc_floor_bottom_left.z))
	TEST_ASSERT(!(session.complete_application(token) || session.state != "drafting" || !session.editor), "Walking away before completion must fail without losing the draft.")
	artist.forceMove(run_loc_floor_bottom_left)
	GLOB.custom_sprite_salon_cooldowns.Cut()
	session.propose(artist)
	token = session.proposal["token"]
	session.accept(recipient, token)
	var/list/applied = session.proposal["packages"]["hair"]
	TEST_ASSERT(!(!session.complete_application(token) || !QDELETED(session)), "A valid completion must apply and end the session.")
	TEST_ASSERT(!(session.complete_application(token) || length(session.awards) != 2), "Replayed completion must not apply or award twice.")
	TEST_ASSERT(custom_sprite_hash(custom_sprite_validate(recipient.dna.custom_hair)) == custom_sprite_hash(custom_sprite_validate(custom_sprite_appearance_drawing(applied["drawing"], FALSE))), "The approved revision must become the recipient's round hair.")
	var/list/history = recipient.custom_sprite_round_history?["hair"]
	TEST_ASSERT(!(!history || !("drawing" in history) || history["drawing"] || !history["hair"]), "Application must keep the previous style, including an explicit empty drawing and base look.")

	var/list/restored = list("hair" = deep_copy_list(history))
	var/datum/custom_sprite_salon/test/restore = new(scissors, artist, recipient, "hair", restored)
	GLOB.custom_sprite_salon_cooldowns.Cut()
	error = restore.propose(artist)
	TEST_ASSERT(!error, "Restoration must open the mirror: [error]")
	token = restore.proposal["token"]
	TEST_ASSERT(!(!restore.accept(recipient, token) || !restore.complete_application(token)), "Restoration must use the same approval and application flow.")
	TEST_ASSERT(!(recipient.dna.custom_hair || !recipient.custom_sprite_round_history["hair"]["drawing"] || length(restore.awards)), "Restoration must swap current and previous styles without awarding achievements.")

	var/datum/custom_sprite_salon/test/tattoo = new(machine, artist, recipient, "markings")
	TEST_ASSERT(istype(tattoo.editor, /datum/custom_sprite_editor/markings/salon), "Tattoo work must use the whole-body canvas.")
	TEST_ASSERT(paint_region(tattoo, BODY_ZONE_L_ARM), "The tattoo canvas must accept paint on the left arm.")
	var/obj/item/bodypart/arm/left/replacement = new
	replacement.replace_limb(recipient)
	TEST_ASSERT(tattoo.participant_problem(), "A replaced limb must invalidate a tattoo that changes it.")
	TEST_ASSERT(!(!tattoo.editor || !tattoo.editor.workspace.edited_directions["2"]), "Invalidation must keep the tattoo draft for export.")
	qdel(tattoo)
	var/datum/custom_sprite_salon/test/hair_session = new(scissors, artist, recipient, "hair", null)
	var/list/other_hair = hair_session.editor.workspace.hair_context.Copy()
	other_hair["style"] = "Mohawk"
	TEST_ASSERT(!hair_session.editor.candidate_problem(custom_style_package("hair", null, null, other_hair)), "Salon imports must allow another unlocked base haircut.")
	other_hair["opacity"] = other_hair["opacity"] == 0.5 ? 1 : 0.5
	TEST_ASSERT(hair_session.editor.candidate_problem(custom_style_package("hair", null, null, other_hair)), "Salon imports must preserve the recipient's other hair settings.")
	recipient.ckey = "salontestbodythief"
	TEST_ASSERT(hair_session.participant_problem(), "A changed controlling player must invalidate the work.")
	recipient.ckey = "salontestrecipient"

/// Transplants a donor's `zone` limb, with its own skin, native markings and paint, onto the recipient. Returns the limb.
/datum/unit_test/custom_sprite_salon/proc/transplant_donor(zone, hair_opacity = 128)
	var/mob/living/carbon/human/donor = allocate(/mob/living/carbon/human/consistent)
	donor.skin_tone = "african2"
	donor.hair_alpha = hair_opacity
	donor.set_hairstyle("Short Hair", update = FALSE)
	donor.set_hair_gradient_style("Fade Up", update = FALSE)
	donor.set_hair_gradient_color("#123456", update = FALSE)
	// Live preferences apply the emissive permission before placing drawings in DNA.
	donor.dna.custom_hair = custom_sprite_appearance_drawing(custom_sprite_test_drawing("2"), FALSE)
	donor.dna.custom_limb_markings = list()
	donor.dna.custom_limb_markings[zone] = custom_sprite_appearance_drawing(custom_sprite_test_drawing(), FALSE)
	donor.dna.body_markings.set_zone_from_list(zone, list("Tiger Stripe" = list("#ff0000", 0)))
	donor.sync_custom_sprite_appearance(refresh_body = TRUE)
	var/obj/item/bodypart/limb = donor.get_bodypart(zone)
	limb.drop_limb(TRUE)
	var/obj/item/bodypart/original = recipient.get_bodypart(zone)
	TEST_ASSERT(limb.replace_limb(recipient), "The fixture's donor limb must attach.")
	qdel(original)
	return limb

/// Applying salon work to other parts leaves a transplanted limb's own skin, native markings and paint alone.
/datum/unit_test/custom_sprite_salon/donor_appearance/Run()
	setup_players()
	var/obj/item/bodypart/arm = transplant_donor(BODY_ZONE_L_ARM)
	var/original_markings = json_encode(body_marking_entries_to_list(arm.markings))
	var/original_draw_color = arm.draw_color
	var/datum/bodypart_overlay/custom_marking/zone = locate(/datum/bodypart_overlay/custom_marking/zone) in arm.bodypart_overlays
	var/zone_hash = zone?.drawing_hash
	TEST_ASSERT(!(arm.skin_tone != "african2" || arm.skin_tone == recipient.skin_tone || !zone_hash || !length(arm.markings)), "The attached fixture must retain differently colored skin, native markings and donor paint.")
	for(var/list/package as anything in list(custom_style_package("hair", null, custom_sprite_test_drawing(), custom_style_live_hair_context(recipient)), custom_style_package("markings", BODY_ZONE_R_ARM, custom_sprite_test_drawing(), null)))
		custom_sprite_apply_round_style(recipient, package)
		TEST_ASSERT(!(recipient.get_bodypart(BODY_ZONE_L_ARM) != arm || arm.owner != recipient || arm.draw_color != original_draw_color || json_encode(body_marking_entries_to_list(arm.markings)) != original_markings || QDELETED(zone) || zone.drawing_hash != zone_hash), "Editing [package["target"]] on another part must preserve the donor arm and its paint.")

/// A transplanted limb's tattoo region starts from its own paint, and round history keeps that paint to restore.
/datum/unit_test/custom_sprite_salon/donor_history/Run()
	setup_players()
	var/obj/item/bodypart/arm = transplant_donor(BODY_ZONE_L_ARM)
	var/datum/bodypart_overlay/custom_marking/zone = locate(/datum/bodypart_overlay/custom_marking/zone) in arm.bodypart_overlays
	var/original_hash = zone.drawing_hash
	var/key = custom_style_key("markings", BODY_ZONE_L_ARM)
	var/datum/custom_sprite_salon/test/session = new(machine, artist, recipient, "markings")
	var/list/start = session.original[key]
	var/list/start_package = start["package"]
	var/datum/custom_sprite_editor/markings/canvas = session.editor
	var/list/results = canvas.region_results()
	var/list/arm_result = results[BODY_ZONE_L_ARM]
	TEST_ASSERT(!(custom_sprite_hash(start_package["drawing"]) != original_hash || custom_sprite_hash(arm_result["drawing"]) != original_hash), "A transplanted limb's region must start from its paint snapshot, even when recipient DNA has no tattoo.")
	TEST_ASSERT(paint_region(session, BODY_ZONE_L_ARM), "The donor arm must be paintable on the tattoo canvas.")
	var/error = session.propose(artist)
	TEST_ASSERT(!error, "The donor tattoo must be proposable: [error]")
	var/token = session.proposal["token"]
	TEST_ASSERT(!(!session.accept(recipient, token) || !session.complete_application(token)), "Approved work on the donor arm must complete.")
	var/list/history = recipient.custom_sprite_round_history?[key]
	TEST_ASSERT(custom_sprite_hash(history?["drawing"]) == original_hash, "Round history must retain the actual donor tattoo for restoration.")
	custom_sprite_apply_round_style(recipient, history)
	var/datum/bodypart_overlay/custom_marking/restored = locate(/datum/bodypart_overlay/custom_marking/zone) in arm.bodypart_overlays
	TEST_ASSERT(restored?.drawing_hash == original_hash, "Restoring round history must restore the donor's original paint.")

/// Hair packages capture a transplanted head's own paint, opacity and gradient, and applying one keeps the head as it was.
/datum/unit_test/custom_sprite_salon/donor_head/Run()
	setup_players()
	var/obj/item/bodypart/head/head = transplant_donor(BODY_ZONE_HEAD)
	var/paint_hash = custom_sprite_hash(head.custom_hair)
	var/original_skin = head.skin_tone
	var/list/package = custom_sprite_live_package(recipient, "hair")
	TEST_ASSERT(!(custom_sprite_hash(package["drawing"]) != paint_hash || package["hair"]["opacity"] != 128 || package["hair"]["gradient_color"] != "#123456"), "Hair packages must capture the attached head's paint, opacity and gradient.")
	custom_sprite_apply_round_style(recipient, package)
	TEST_ASSERT(!(head.skin_tone != original_skin || head.hair_alpha != 128 || custom_sprite_hash(head.custom_hair) != paint_hash), "Applying hair must preserve donor head identity and its unrelated appearance.")

/// A species' native hair opacity stays implicit in salon packages, so saving custom hair over it works.
/datum/unit_test/custom_sprite_salon_native_hair_opacity/Run()
	for(var/species_id in list(SPECIES_ETHEREAL, SPECIES_SLIMESTART))
		var/datum/client_interface/mock_client = allocate(/datum/client_interface)
		var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
		// Species choices follow the roundstart config, which CI doesn't load, so pin the species directly.
		preferences.value_cache[/datum/preference/choiced/species] = GLOB.species_list[species_id]
		preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/hairstyle], "Short Hair")
		preferences.write_preference(GLOB.preference_entries[/datum/preference/toggle/allow_mismatched_parts], FALSE)
		preferences.write_preference(GLOB.preference_entries[/datum/preference/toggle/mutant_toggle/hair_opacity], FALSE)
		var/mob/living/carbon/human/recipient = allocate(/mob/living/carbon/human/consistent)
		preferences.apply_prefs_to(recipient, TRUE, visuals_only = TRUE)
		var/obj/item/bodypart/head/head = recipient.get_bodypart(BODY_ZONE_HEAD)
		TEST_ASSERT(!recipient.hair_alpha && head.hair_alpha < 255, "The fixture must have the species' native hair opacity without an override.")
		var/list/package = custom_sprite_live_package(recipient, "hair")
		TEST_ASSERT(isnull(package["hair"]["opacity"]), "Native [species_id] opacity must remain the default in a salon package, not become an unsupported override.")
		package["drawing"] = custom_sprite_test_drawing()
		var/error = preferences.commit_custom_style(package, preferences.default_slot)
		TEST_ASSERT(!error, "Saving custom hair with native [species_id] opacity must succeed: [error]")

/// An opaque donor head on a translucent-haired species stays explicitly opaque in live and exported packages and when applied.
/datum/unit_test/custom_sprite_salon/donor_opaque_hair/Run()
	setup_players()
	recipient.set_species(/datum/species/ethereal)
	var/obj/item/bodypart/head/head = transplant_donor(BODY_ZONE_HEAD, 255)
	TEST_ASSERT(!(recipient.hair_alpha || recipient.dna.species.hair_alpha >= 255 || head.hair_alpha != 255), "The donor head must have opaque hair on a body whose native hair is translucent.")
	var/list/package = custom_sprite_live_package(recipient, "hair")
	var/list/parsed = custom_style_parse(custom_style_export_text(package))
	TEST_ASSERT(!(package["hair"]["opacity"] != 255 || parsed["error"] || parsed["package"]["hair"]["opacity"] != 255), "A donor's opaque hair must remain explicitly opaque in live and exported packages.")
	custom_sprite_apply_round_style(recipient, package)
	TEST_ASSERT(head.hair_alpha == 255, "Applying a salon package must not make opaque donor hair translucent.")

/// A recipient's save of applied work keeps the replaced style, waits for an open whole-body editor, and stays bound to their spawn slot and character.
/datum/unit_test/custom_sprite_salon_recipient_save/Run()
	var/mob/living/carbon/human/consistent/recipient = allocate(/mob/living/carbon/human/consistent)
	var/datum/client_interface/mock_client = new
	recipient.mock_client = mock_client
	recipient.ckey = "salontestsaver"
	mock_client.ckey = recipient.ckey
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	mock_client.prefs = preferences
	GLOB.preferences_datums[recipient.ckey] = preferences
	recipient.mind_initialize()
	recipient.mind.original_character_slot_index = preferences.default_slot
	recipient.real_name = preferences.read_preference(/datum/preference/name/real_name)
	var/list/package = custom_style_package("markings", BODY_ZONE_L_ARM, custom_sprite_test_drawing(), null)
	custom_sprite_apply_round_style(recipient, package)
	var/list/applied = list()
	applied[custom_style_key("markings", BODY_ZONE_L_ARM)] = package
	var/datum/custom_sprite_mirror/mirror = new(null, recipient, applied, preferences.default_slot)
	TEST_ASSERT(!(!mirror.save_style(recipient) || custom_sprite_hash(preferences.custom_limb_markings?[BODY_ZONE_L_ARM]) != custom_sprite_hash(package["drawing"])), "The recipient must be able to save an applied style: [mirror.save_message]")
	TEST_ASSERT(preferences.custom_style_previous_package("markings", BODY_ZONE_L_ARM), "A salon save must keep the replaced style as previous.")
	// Character setup's whole-body editor holds a draft of every region, so any markings save waits for it.
	var/datum/custom_sprite_editor/markings/unified_test/setup_editor = new(preferences, BODY_ZONE_R_LEG)
	LAZYSET(preferences.custom_sprite_editors, "markings", setup_editor)
	TEST_ASSERT(!mirror.save_style(recipient), "A salon markings save must wait while the whole-body editor is open in character setup.")
	setup_editor.finish(FALSE)
	// Admin-spawned bodies record no slot, but they are still this player's character.
	recipient.mind.original_character_slot_index = null
	custom_sprite_apply_round_style(recipient, package)
	TEST_ASSERT(mirror.save_style(recipient), "A character spawned without a recorded slot must still be able to save: [mirror.save_message]")
	recipient.mind.original_character_slot_index = preferences.default_slot + 1
	TEST_ASSERT(!(mirror.save_style(recipient) || mirror.save_state != "error"), "Saves must stay bound to the slot the character spawned with.")
	recipient.mind.original_character_slot_index = preferences.default_slot
	mirror.slot = preferences.default_slot
	recipient.real_name = "Someone Else Entirely"
	TEST_ASSERT(!mirror.save_style(recipient), "Saves must reject a slot belonging to another character.")
	qdel(mirror)
	recipient.ckey = null

/// Drops the test's preferences registration even when an assertion stopped the test early.
/datum/unit_test/custom_sprite_salon_recipient_save/Destroy()
	GLOB.preferences_datums -= "salontestsaver"
	return ..()

/// A taur's tattoo canvas is wide with a taur region and no legs, its paint snapshot survives dummies and application, and consent binds to the organ.
/datum/unit_test/custom_sprite_salon/taur/Run()
	setup_players()
	var/obj/item/organ/taur_body/organ = custom_sprite_test_taur(recipient)
	TEST_ASSERT(organ, "The salon fixture needs a real taur organ.")
	TEST_ASSERT(!custom_sprite_salon_target_problem(recipient, "markings", "taur"), "An exposed taur organ must be a supported tattoo target.")
	TEST_ASSERT(custom_sprite_salon_target_problem(recipient, "markings", BODY_ZONE_L_LEG), "Hidden taur leg slots must remain unsupported tattoo targets.")
	recipient.dna.custom_limb_markings = list("taur" = custom_sprite_test_wide_drawing(repeat_string(64, "2")))
	recipient.sync_custom_sprite_appearance(refresh_body = TRUE)
	var/obj/item/bodypart/chest = recipient.get_bodypart(BODY_ZONE_CHEST)
	chest.apply_custom_marking(custom_sprite_test_wide_drawing(), /datum/bodypart_overlay/custom_marking/taur/zone)
	var/list/current = custom_sprite_live_package(recipient, "markings", "taur")
	TEST_ASSERT(!(!current?["drawing"] || current["drawing"]["version"] != 3 || custom_sprite_hash(current["drawing"]) == custom_sprite_hash(custom_sprite_validate(recipient.dna.custom_limb_markings["taur"]))), "Live taur capture must read its independent chest overlay snapshot.")
	var/mob/living/carbon/human/dummy/preview = custom_sprite_salon_dummy(recipient)
	allocated += preview
	TEST_ASSERT(!(!preview.get_organ_slot(ORGAN_SLOT_EXTERNAL_TAUR) || custom_style_package_hash(custom_sprite_live_package(preview, "markings", "taur")) != custom_style_package_hash(current)), "Salon dummies must preserve the actual taur organ and its independent paint snapshot.")
	if(current?["drawing"])
		custom_sprite_apply_round_style(recipient, custom_style_package("markings", "taur", null, null), FALSE)
		TEST_ASSERT(!custom_sprite_live_package(recipient, "markings", "taur")?["drawing"], "Clearing a salon taur tattoo must remove its paint.")
		custom_sprite_apply_round_style(recipient, current, FALSE)
		TEST_ASSERT(custom_sprite_hash(custom_sprite_live_package(recipient, "markings", "taur")?["drawing"]) == custom_sprite_hash(custom_sprite_appearance_drawing(current["drawing"], FALSE)), "Salon application must restore the independent taur paint snapshot.")
	var/datum/custom_sprite_salon/test/session = new(machine, artist, recipient, "markings")
	var/datum/custom_sprite_editor/markings/canvas = session.editor
	TEST_ASSERT(!(canvas.workspace.width != CUSTOM_SPRITE_TAUR_WIDTH || !(CUSTOM_MARKING_ZONE_TAUR in canvas.region_zones) || (BODY_ZONE_L_LEG in canvas.region_zones)), "A taur's tattoo canvas must be wide, with a taur region and no leg regions.")
	TEST_ASSERT(paint_region(session, CUSTOM_MARKING_ZONE_TAUR), "The taur region must be paintable.")
	TEST_ASSERT(!session.participant_problem(), "Taur consent must bind to the existing chest and external organ: [session.participant_problem()]")
	var/obj/item/organ/taur_body/replacement = allocate(organ.type)
	var/datum/bodypart_overlay/mutant/taur_body/replacement_overlay = replacement.bodypart_overlay
	replacement_overlay.set_appearance_from_name("Cow (Spotted)")
	replacement_overlay.imprint_on_next_insertion = FALSE
	allocated += organ
	replacement.Insert(recipient, special = TRUE)
	TEST_ASSERT(session.participant_problem(), "Replacing the taur organ while retaining the chest must invalidate a tattoo that changes it.")

/// How many pixels a mask's rows mark.
/proc/custom_sprite_test_mask_count(list/rows)
	. = 0
	for(var/row in rows)
		. += length(replacetext(row, "0", ""))

/// The first row, from 0, in which a mask marks a pixel, or null.
/proc/custom_sprite_test_mask_top(list/rows)
	for(var/y in 1 to length(rows))
		if(findtext(rows[y], "1"))
			return y - 1
	return null

/// A hand zone paints only a few rows above the hand, inside its arm, as its own overlay, and clothing coverage follows gloves, jumpsuits and rolled-up sleeves.
/datum/unit_test/custom_sprite_salon/hands_and_coverage/Run()
	setup_players()
	var/list/arm_mask = custom_sprite_body_draw_mask(recipient, BODY_ZONE_L_ARM)["2"]
	var/list/hand_mask = custom_sprite_body_draw_mask(recipient, BODY_ZONE_PRECISE_L_HAND)["2"]
	var/list/hand_only = custom_sprite_body_silhouette(recipient, BODY_ZONE_PRECISE_L_HAND)
	var/obj/item/bodypart/arm = recipient.get_bodypart(BODY_ZONE_L_ARM)
	var/list/hand_bounds = custom_sprite_icon_bounds(custom_sprite_silhouette(arm, TRUE), SOUTH)
	TEST_ASSERT(!(!hand_only || !hand_bounds || !custom_sprite_test_mask_count(hand_mask) || custom_sprite_test_mask_count(hand_mask) >= custom_sprite_test_mask_count(arm_mask)), "A hand zone must paint a smaller part of its arm.")
	TEST_ASSERT(!(custom_sprite_test_mask_top(hand_mask) < hand_bounds[2] - 3 || custom_sprite_test_mask_top(arm_mask) >= custom_sprite_test_mask_top(hand_mask)), "Hand paint may only reach a few rows above the hand.")
	for(var/y in 1 to 32)
		for(var/x in 1 to 32)
			TEST_ASSERT(!(copytext(hand_mask[y], x, x + 1) == "1" && copytext(arm_mask[y], x, x + 1) != "1"), "A hand zone must stay within its arm's silhouette.")
	var/list/hand_package = custom_style_package("markings", BODY_ZONE_PRECISE_L_HAND, custom_sprite_test_drawing("1"), null)
	var/list/arm_package = custom_style_package("markings", BODY_ZONE_L_ARM, custom_sprite_test_drawing("2"), null)
	custom_sprite_apply_round_style(recipient, hand_package)
	custom_sprite_apply_round_style(recipient, arm_package)
	var/hand_overlays = 0
	var/zone_overlays = 0
	for(var/datum/bodypart_overlay/custom_marking/marking in arm.bodypart_overlays)
		if(marking.type == /datum/bodypart_overlay/custom_marking/zone/hand)
			hand_overlays++
		else if(marking.type == /datum/bodypart_overlay/custom_marking/zone)
			zone_overlays++
	TEST_ASSERT(!(hand_overlays != 1 || zone_overlays != 1), "Hand and arm paint must be independent overlays on the arm.")
	TEST_ASSERT(!(custom_style_package_hash(custom_sprite_live_package(recipient, "markings", BODY_ZONE_PRECISE_L_HAND)) != custom_style_package_hash(custom_sprite_live_package_from(hand_package, recipient)) || custom_style_package_hash(custom_sprite_live_package(recipient, "markings", BODY_ZONE_L_ARM)) != custom_style_package_hash(custom_sprite_live_package_from(arm_package, recipient))), "Live hand and arm styles must read back their own drawings.")
	TEST_ASSERT(!custom_sprite_salon_target_problem(recipient, "markings", BODY_ZONE_PRECISE_L_HAND), "A bare hand must be tattooable.")
	var/obj/item/clothing/gloves/gloves = allocate(/obj/item/clothing/gloves/color/black)
	recipient.equip_to_slot_if_possible(gloves, ITEM_SLOT_GLOVES)
	TEST_ASSERT(!(!custom_sprite_zone_covered(recipient, BODY_ZONE_PRECISE_L_HAND) || custom_sprite_zone_covered(recipient, BODY_ZONE_L_ARM)), "Gloves must cover hands without covering arms.")
	TEST_ASSERT(custom_sprite_salon_target_problem(recipient, "markings", BODY_ZONE_PRECISE_L_HAND), "Tattooing a gloved hand must be refused.")
	var/obj/item/clothing/under/uniform = allocate(/obj/item/clothing/under/color/grey)
	recipient.equip_to_slot_if_possible(uniform, ITEM_SLOT_ICLOTHING)
	TEST_ASSERT(!(!custom_sprite_zone_covered(recipient, BODY_ZONE_L_ARM) || !custom_sprite_zone_covered(recipient, BODY_ZONE_CHEST)), "A jumpsuit must cover the arms and torso.")
	TEST_ASSERT(uniform.can_adjust && !uniform.alt_covers_chest, "The fixture jumpsuit must roll down to bare the torso and arms.")
	uniform.toggle_jumpsuit_adjust()
	TEST_ASSERT(!(custom_sprite_zone_covered(recipient, BODY_ZONE_L_ARM) || custom_sprite_salon_target_problem(recipient, "markings", BODY_ZONE_L_ARM)), "Rolled-up sleeves must expose the arms for tattooing.")

/// Opening or rebuilding a mirror-locked view keeps the tattoo already there, without making that view editable.
/datum/unit_test/custom_sprite_salon/locked_paint/Run()
	setup_players()
	var/obj/item/bodypart/chest = artist.get_bodypart(BODY_ZONE_CHEST)
	var/icon/silhouette = custom_sprite_silhouette(chest)
	var/list/point
	for(var/y in 0 to 31)
		for(var/x in 0 to 31)
			if(silhouette.GetPixel(x + 1, 32 - y, "", NORTH))
				point = list(x, y)
	TEST_ASSERT(point, "The fixture needs a back-facing chest pixel.")
	var/list/drawing = custom_sprite_reopen_test_drawing(point[1], point[2], "#ffffff")
	drawing["dirs"]["1"] = drawing["dirs"]["2"]
	drawing["dirs"] -= "2"
	custom_sprite_apply_round_style(artist, custom_style_package("markings", BODY_ZONE_CHEST, drawing, null))
	var/datum/custom_sprite_salon/test/session = new(machine, artist, artist, "markings")
	var/datum/custom_sprite_editor/markings/canvas = session.editor
	var/list/start = session.original[custom_style_key("markings", BODY_ZONE_CHEST)]
	var/list/start_package = start["package"]
	var/original_hash = custom_sprite_hash(start_package["drawing"])
	for(var/rebuild in 1 to 2)
		var/list/results = canvas.region_results()
		var/list/chest_result = results[BODY_ZONE_CHEST]
		TEST_ASSERT(!(chest_result["changed"] || custom_sprite_hash(chest_result["drawing"]) != original_hash), "Opening or rebuilding a mirror-locked view must preserve its existing tattoo.")
		TEST_ASSERT(!canvas.workspace.is_point_allowed(point[1], point[2], "1"), "Preserving locked paint must not make the back view editable.")
		canvas.rebuild_resources()

/// Salon base-marking changes stay in the draft, leaving the artist's preferences and the recipient alone until approved, and withdraw an earlier approval.
/datum/unit_test/custom_sprite_salon/marking_ownership/Run()
	setup_players()
	var/previous_preferences = GLOB.preferences_datums[artist.ckey]
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, artist.mock_client)
	GLOB.preferences_datums[artist.ckey] = preferences
	var/datum/custom_sprite_salon/test/session = new(machine, artist, recipient, "markings")
	var/datum/custom_sprite_editor/markings/canvas = session.editor
	var/before = json_encode(preferences.body_markings.serialize())
	var/name = GLOB.body_markings_per_limb[BODY_ZONE_CHEST][1]
	var/recipient_before = json_encode(recipient.dna.body_markings.serialize())
	TEST_ASSERT(canvas.write_region_marking(BODY_ZONE_CHEST, null, name, "#112233"), "The tattoo canvas must offer the torso's native markings as part of its draft.")
	TEST_ASSERT(json_encode(preferences.body_markings.serialize()) == before, "Salon base-marking actions must leave the artist's preferences untouched.")
	TEST_ASSERT(json_encode(recipient.dna.body_markings.serialize()) == recipient_before, "Changing a tattoo preset must not change the recipient before approval.")
	canvas.workspace.undo()
	TEST_ASSERT(!length(canvas.workspace.markings_context[BODY_ZONE_CHEST]), "Undo must remove the draft's new tattoo preset.")
	canvas.workspace.redo()
	canvas.rebuild_resources()
	var/list/chest_markings = canvas.workspace.markings_context[BODY_ZONE_CHEST]
	var/list/entry = chest_markings[1]
	// Emission set behind the window's back: results are cached by history position, so drop them.
	entry["emissive"] = TRUE
	canvas.results_cache = null
	TEST_ASSERT(session.propose(artist), "Disallowed native emission must be rejected before approval, not after applying.")
	entry["emissive"] = FALSE
	canvas.results_cache = null
	var/problem = session.propose(artist)
	TEST_ASSERT(!problem, "A native-marking-only change must be reviewable: [problem]")
	var/token = session.proposal["token"]
	canvas.write_region_marking(BODY_ZONE_CHEST, 1, name, "#445566")
	TEST_ASSERT(!(session.proposal || session.accept(recipient, token)), "Changing base markings must withdraw an existing approval.")
	GLOB.custom_sprite_salon_cooldowns.Cut()
	session.propose(artist)
	token = session.proposal["token"]
	session.accept(recipient, token)
	session.complete_application(token)
	TEST_ASSERT(recipient.dna.body_markings.find_entry(BODY_ZONE_CHEST, name)?.get_color() == "#445566", "Approved tattoo presets must apply to the recipient's torso.")
	GLOB.preferences_datums[artist.ckey] = previous_preferences

/// A salon change to the base hair waits for the recipient's approval before it reaches them.
/datum/unit_test/custom_sprite_salon/hair_controls/Run()
	setup_players()
	for(var/target in GLOB.custom_style_hair_targets)
		var/datum/custom_sprite_salon/test/session = new(scissors, artist, recipient, target)
		var/datum/custom_sprite_editor/salon/editor = session.editor
		var/list/hair = editor.workspace.hair_context.Copy()
		for(var/style in editor.available_hairstyles())
			var/datum/sprite_accessory/accessory = custom_style_hair_accessories(target)[style]
			if(style != hair["style"] && !accessory.locked)
				hair["style"] = style
				break
		var/before = custom_style_package_hash(custom_sprite_live_package(recipient, target))
		var/revision = editor.draft_revision
		TEST_ASSERT(!(!editor.apply_hair_context(hair, "Change hairstyle") || editor.draft_revision == revision), "Changing the salon's base hair must update the draft revision.")
		TEST_ASSERT(custom_style_package_hash(custom_sprite_live_package(recipient, target)) == before, "The recipient's live base hair must wait for approval.")
		var/problem = session.propose(artist)
		TEST_ASSERT(!problem, "A base-hair-only change must be reviewable: [problem]")
		var/token = session.proposal["token"]
		session.accept(recipient, token)
		session.complete_application(token)
		var/list/applied = custom_style_live_hair_context(recipient, target)
		TEST_ASSERT(applied["style"] == hair["style"], "Approved base hair must be applied to the recipient.")
		GLOB.custom_sprite_salon_cooldowns.Cut()

/// Working on yourself needs no approval and awards nothing, the Back view needs a held or mounted mirror, and a haircut can't change glow or opacity.
/datum/unit_test/custom_sprite_salon/self_styling/Run()
	setup_players()
	TEST_ASSERT(!custom_sprite_salon_start_problem(scissors, artist, artist, "hair"), "Cutting your own hair must be allowed: [custom_sprite_salon_start_problem(scissors, artist, artist, "hair")]")
	var/datum/custom_sprite_salon/test/session = new(scissors, artist, artist, "hair", null)
	TEST_ASSERT(!(!session.self_work || !session.editor.can_change_hair()), "Self-styling must own the session and allow a new haircut.")
	TEST_ASSERT(json_encode(session.locked_directions()) == json_encode(list("1")), "Without a mirror, the back view must be locked.")
	var/list/bounds = session.editor.workspace.draw_bounds["1"]
	TEST_ASSERT(!(bounds[3] >= bounds[1] || session.editor.workspace.is_point_allowed(16, 10, "1")), "A locked view must have no paintable pixels.")
	TEST_ASSERT(paint(session), "The front view must stay paintable without a mirror.")
	var/list/package = session.editor.current_package()
	TEST_ASSERT(!session.locked_view_problem(list("hair" = package)), "Painting only the front must pass the mirror check.")
	var/list/back_painted = deep_copy_list(package)
	back_painted["drawing"] = custom_sprite_test_drawing()
	TEST_ASSERT(session.locked_view_problem(list("hair" = back_painted)), "Changing a locked view must need a mirror.")
	var/obj/item/hhmirror/mirror = allocate(/obj/item/hhmirror)
	artist.dropItemToGround(machine)
	TEST_ASSERT(artist.put_in_inactive_hand(mirror), "The fixture must be able to hold the mirror.")
	// Picking the mirror up must free the view without reopening the editor.
	var/list/back_stroke = list("type" = "pencil", "layer" = 1, "dir" = "1", "color" = "[session.editor.workspace.palette[1]]ff", "points" = list(list(16, 10)))
	TEST_ASSERT(!(session.locked_directions() || session.locked_view_problem(list("hair" = back_painted)) || !session.editor.workspace.new_transaction(deep_copy_list(back_stroke))), "A held hand mirror must unlock the back view at once.")
	artist.dropItemToGround(mirror)
	TEST_ASSERT(!(!session.locked_directions() || session.editor.workspace.new_transaction(deep_copy_list(back_stroke))), "Dropping the mirror must lock the back view again at once.")
	artist.put_in_inactive_hand(mirror)
	bounds = session.editor.workspace.draw_bounds["1"]
	TEST_ASSERT(bounds[3] >= bounds[1], "Picking up a mirror must immediately unlock the UI bounds before another editor action.")
	TEST_ASSERT(session.editor.workspace.new_transaction(deep_copy_list(back_stroke)), "Holding the mirror again must unlock the back view.")
	artist.dropItemToGround(mirror)
	var/obj/structure/mirror/wall_mirror = allocate(/obj/structure/mirror, locate(run_loc_floor_bottom_left.x + 1, run_loc_floor_bottom_left.y, run_loc_floor_bottom_left.z))
	TEST_ASSERT(!(session.locked_directions() || !session.editor.workspace.new_transaction(deep_copy_list(back_stroke))), "Standing next to a wall mirror must unlock the back view.")
	qdel(wall_mirror)
	TEST_ASSERT(session.locked_directions(), "Losing the mirror must lock the back view again.")
	// The back view was painted with a mirror at hand; keep one so the work can still be finished.
	artist.put_in_inactive_hand(mirror)
	// Self work applies without a consent step.
	var/error = session.propose(artist)
	TEST_ASSERT(!(error || session.state != "applying"), "Finishing your own work must start applying at once: [error]")
	TEST_ASSERT(!session.mirror, "Self work must not open an approval mirror.")
	TEST_ASSERT(session.complete_application(session.proposal["token"]), "Self work must apply.")
	TEST_ASSERT(!length(session.awards), "Styling yourself must not award achievements.")
	TEST_ASSERT(artist.dna.custom_hair, "Self work must apply its drawing.")
	// A haircut may change the style and color, but not the rest of the look.
	var/datum/custom_sprite_salon/test/haircut = new(scissors, artist, artist, "hair", null)
	var/list/restyle = haircut.editor.workspace.hair_context.Copy()
	restyle["style"] = /datum/sprite_accessory/hair/bedhead::name
	TEST_ASSERT(haircut.editor.apply_hair_context(restyle, "Change hairstyle"), "Self-styling must be able to change the hairstyle: [haircut.editor.transfer_error]")
	var/list/glowing = haircut.editor.workspace.hair_context.Copy()
	glowing["emissive"] = TRUE
	TEST_ASSERT(!(haircut.editor.apply_hair_context(glowing, "Change hair") || !haircut.editor.transfer_error), "A haircut must not change hair glow or opacity.")
	qdel(haircut)

/// Each drawing target and each person worked on keeps its own draft, and each tool resumes only its own work.
/datum/unit_test/custom_sprite_salon/separate_drafts/Run()
	setup_players()
	var/datum/custom_sprite_salon/test/haircut = new(scissors, artist, recipient, "hair")
	var/datum/custom_sprite_salon/test/tattoo = new(machine, artist, recipient, "markings")
	TEST_ASSERT(!(custom_sprite_salon_session(artist.ckey, "hair", recipient.ckey) != haircut || custom_sprite_salon_session(artist.ckey, "markings", recipient.ckey) != tattoo), "Hair and the whole-body tattoo must keep separate drafts.")
	TEST_ASSERT(length(custom_sprite_salon_sessions_for(artist.ckey)) == 2, "An artist may hold a draft per drawing target.")
	TEST_ASSERT(!(length(custom_sprite_salon_sessions_for_tool(artist.ckey, scissors)) != 1 || custom_sprite_salon_sessions_for_tool(artist.ckey, scissors)[1] != haircut), "Scissors must resume hair work, not tattoo work.")
	TEST_ASSERT(!(length(custom_sprite_salon_sessions_for_tool(artist.ckey, machine)) != 1 || custom_sprite_salon_sessions_for_tool(artist.ckey, machine)[1] != tattoo), "A tattoo machine must resume tattoo work, not hair work.")
	qdel(haircut)
	TEST_ASSERT(!(custom_sprite_salon_session(artist.ckey, "hair", recipient.ckey) || custom_sprite_salon_session(artist.ckey, "markings", recipient.ckey) != tattoo), "Discarding one draft must leave the others alone.")
	var/datum/custom_sprite_salon/test/facial = new(scissors, artist, recipient, "facial_hair")
	TEST_ASSERT(!(length(custom_sprite_salon_sessions_for_tool(artist.ckey, scissors)) != 1 || custom_sprite_salon_sessions_for_tool(artist.ckey, scissors)[1] != facial), "Hair and facial hair must be separate drafts.")
	// Each person worked on keeps their own draft, so tattooing one never discards another's.
	var/datum/custom_sprite_salon/test/own = new(machine, artist, artist, "markings")
	TEST_ASSERT(!(custom_sprite_salon_session(artist.ckey, "markings", recipient.ckey) != tattoo || custom_sprite_salon_session(artist.ckey, "markings", artist.ckey) != own), "Tattoo drafts for two people must be kept apart.")
	TEST_ASSERT(length(custom_sprite_salon_sessions_for_tool(artist.ckey, machine)) == 2, "The tattoo machine must offer both tattoo drafts.")
	qdel(own)
	TEST_ASSERT(custom_sprite_salon_session(artist.ckey, "markings", recipient.ckey) == tattoo, "Discarding one person's draft must keep the other's.")

/// The tattoo canvas maps the recipient's own regions, customised limb sprites included, and every pixel a region owns is paintable.
/datum/unit_test/custom_sprite_salon/tattoo_geometry/Run()
	setup_players()
	var/obj/item/bodypart/limb = recipient.get_bodypart(BODY_ZONE_L_ARM)
	// Same bodypart type, but a different sprite selected through character customization.
	limb.change_appearance(BODYPART_ICON_HUMANOID, SPECIES_HUMANOID, TRUE, FALSE)
	var/list/zones = custom_sprite_present_regions(recipient)
	var/list/expected = custom_sprite_region_map(recipient, zones, 32)
	var/datum/custom_sprite_salon/test/session = new(machine, artist, recipient, "markings")
	var/datum/custom_sprite_editor/markings/canvas = session.editor
	TEST_ASSERT(!(json_encode(canvas.region_zones) != json_encode(zones) || json_encode(canvas.region_map) != json_encode(expected)), "The tattoo canvas must map the recipient's own regions, customized limbs included.")
	var/obj/item/bodypart/preview_limb = canvas.preview_body.get_bodypart(BODY_ZONE_L_ARM)
	TEST_ASSERT(!(preview_limb.custom_sprite_icon_file() != limb.custom_sprite_icon_file() || preview_limb.limb_id != limb.limb_id), "Salon previews must preserve custom limb sprite files and state IDs.")
	var/index = "[canvas.region_zones.Find(BODY_ZONE_L_ARM)]"
	for(var/direction in GLOB.cardinals)
		var/list/rows = expected["[direction]"]
		for(var/y in 0 to 31)
			for(var/x in 0 to 31)
				TEST_ASSERT(!(copytext(rows[y + 1], x + 1, x + 2) == index && !canvas.workspace.is_point_allowed(x, y, "[direction]")), "Every left arm pixel must be paintable in direction [direction].")

/// The recipient's accept choice binds to the reviewed proposal, only permanent acceptance saves and only after applying, stale or late actions fail, and export applies nothing.
/datum/unit_test/custom_sprite_salon/mirror_choices/Run()
	setup_players()
	var/datum/client_interface/player = recipient.mock_client
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, player)
	player.prefs = preferences
	GLOB.preferences_datums[recipient.ckey] = preferences
	recipient.real_name = preferences.read_preference(/datum/preference/name/real_name)
	recipient.mind_initialize()
	recipient.mind.original_character_slot_index = preferences.default_slot
	for(var/permanent in list(FALSE, TRUE))
		GLOB.custom_sprite_salon_cooldowns.Cut()
		custom_sprite_apply_round_style(recipient, custom_style_package("markings", BODY_ZONE_L_ARM, null, null))
		var/datum/custom_sprite_salon/test/session = new(machine, artist, recipient, "markings")
		paint_region(session, BODY_ZONE_L_ARM)
		session.propose(artist)
		var/datum/custom_sprite_mirror/mirror = session.mirror
		var/list/prior = preferences.custom_style_saved_package("markings", BODY_ZONE_L_ARM)
		var/old_hash = custom_style_package_hash(prior)
		var/token = session.proposal["token"]
		var/datum/tgui/ui = new(recipient, mirror, "CustomSpriteMirror")
		mirror.ui_act("export", list("token" = "stale"), ui)
		TEST_ASSERT(!(mirror.save_message || session.state != "awaiting approval"), "A stale export must do nothing.")
		mirror.ui_act("export", list("token" = token), ui)
		TEST_ASSERT(!(session.state != "awaiting approval" || custom_style_package_hash(preferences.custom_style_saved_package("markings", BODY_ZONE_L_ARM)) != old_hash), "Export must be available before acceptance without applying or saving the proposal.")
		mirror.ui_act(permanent ? "acceptPermanent" : "accept", list("token" = token), ui)
		qdel(ui)
		TEST_ASSERT(!(session.state != "applying" || session.save_on_completion != permanent), "The recipient's acceptance choice must bind to the reviewed proposal.")
		TEST_ASSERT(custom_style_package_hash(preferences.custom_style_saved_package("markings", BODY_ZONE_L_ARM)) == old_hash, "Approval must not save before application completes.")
		var/list/applied = session.proposal["packages"][custom_style_key("markings", BODY_ZONE_L_ARM)]
		TEST_ASSERT(session.complete_application(token), "Valid reviewed work must still apply.")
		var/saved_hash = custom_style_package_hash(preferences.custom_style_saved_package("markings", BODY_ZONE_L_ARM))
		TEST_ASSERT(saved_hash == (permanent ? custom_style_package_hash(applied) : old_hash), "Only permanent acceptance may save the applied proposal.")
		TEST_ASSERT(!(permanent && custom_style_package_hash(preferences.custom_style_previous_package("markings", BODY_ZONE_L_ARM)) != old_hash), "Permanent acceptance must keep the replaced saved style.")
	GLOB.custom_sprite_salon_cooldowns.Cut()
	var/datum/custom_sprite_salon/test/session = new(scissors, artist, recipient, "hair")
	paint(session)
	session.propose(artist)
	var/token = session.proposal["token"]
	session.accept(recipient, token, save_permanently = TRUE)
	TEST_ASSERT(!(session.complete_application(token, finished = FALSE) || session.save_on_completion || session.state != "drafting"), "Interrupted work must discard permanent-save authorization and retain the draft.")
	GLOB.custom_sprite_salon_cooldowns.Cut()
	session.propose(artist)
	token = session.proposal["token"]
	session.mirror.expires_at = world.time
	TEST_ASSERT(!(session.accept(recipient, token, save_permanently = TRUE) || session.state != "drafting" || session.save_on_completion), "A late approval must fail even before the expiry timer runs.")
	GLOB.preferences_datums -= recipient.ckey

/// Only regions the draft changes are proposed, applied and remembered.
/datum/unit_test/custom_sprite_salon/touched_regions/Run()
	setup_players()
	var/datum/custom_sprite_salon/test/session = new(machine, artist, recipient, "markings")
	var/datum/custom_sprite_editor/markings/canvas = session.editor
	TEST_ASSERT(session.propose(artist), "An untouched canvas must not be proposed.")
	var/list/before = custom_sprite_live_packages(recipient, "markings")
	TEST_ASSERT(paint_region(session, BODY_ZONE_L_ARM), "The fixture must paint the left arm.")
	var/name = GLOB.body_markings_per_limb[BODY_ZONE_CHEST][1]
	TEST_ASSERT(canvas.write_region_marking(BODY_ZONE_CHEST, null, name, "#112233"), "The fixture must give the torso a base marking.")
	var/error = session.propose(artist)
	TEST_ASSERT(!error, "Touched regions must be proposable: [error]")
	var/arm_key = custom_style_key("markings", BODY_ZONE_L_ARM)
	var/chest_key = custom_style_key("markings", BODY_ZONE_CHEST)
	var/list/packages = session.proposal["packages"]
	TEST_ASSERT(!(length(packages) != 2 || !packages[arm_key] || !packages[chest_key]), "The proposal must carry exactly the touched regions: [json_encode(assoc_to_keys(packages))]")
	var/token = session.proposal["token"]
	TEST_ASSERT(!(!session.accept(recipient, token) || !session.complete_application(token)), "Approved touched regions must apply.")
	var/list/after = custom_sprite_live_packages(recipient, "markings")
	for(var/key, package in before)
		var/changed = custom_style_package_hash(package) != custom_style_package_hash(after[key])
		TEST_ASSERT(changed == (key in list(arm_key, chest_key)), "Only touched regions may change on the recipient: [key]")
	TEST_ASSERT(json_encode(sort_list(assoc_to_keys(recipient.custom_sprite_round_history))) == json_encode(sort_list(list(arm_key, chest_key))), "Each applied region must keep its own history entry.")
	TEST_ASSERT(length(session.awards) == 2, "One application awards the pair once, however many regions it changes.")

/// Only the regions a tattoo changes are checked and applied; the rest may change, or be covered, while it waits.
/datum/unit_test/custom_sprite_salon/untouched_changes/Run()
	setup_players()
	var/datum/custom_sprite_salon/test/session = new(machine, artist, recipient, "markings")
	TEST_ASSERT(paint_region(session, BODY_ZONE_L_ARM), "The fixture must paint the left arm.")
	var/obj/item/clothing/gloves/gloves = allocate(/obj/item/clothing/gloves/color/black)
	recipient.equip_to_slot_if_possible(gloves, ITEM_SLOT_GLOVES)
	var/obj/item/bodypart/leg/right/new_leg = allocate(/obj/item/bodypart/leg/right)
	new_leg.replace_limb(recipient)
	var/error = session.propose(artist)
	TEST_ASSERT(!error, "Covered or replaced regions the tattoo doesn't touch must not block it: [error]")
	// Someone else changes the leg while the recipient is still looking at the mirror.
	custom_sprite_apply_round_style(recipient, custom_style_package("markings", BODY_ZONE_R_LEG, custom_sprite_test_drawing(), null))
	var/leg_hash = custom_style_package_hash(custom_sprite_live_package(recipient, "markings", BODY_ZONE_R_LEG))
	var/token = session.proposal["token"]
	TEST_ASSERT(!(!session.accept(recipient, token) || !session.complete_application(token)), "The touched arm must still apply after an untouched region changed.")
	TEST_ASSERT(custom_style_package_hash(custom_sprite_live_package(recipient, "markings", BODY_ZONE_R_LEG)) == leg_hash, "Applying must leave an untouched region's newer look alone.")
	// A second draft touches the hand, which the gloves then cover.
	recipient.dropItemToGround(gloves)
	var/datum/custom_sprite_salon/test/second = new(machine, artist, recipient, "markings")
	TEST_ASSERT(paint_region(second, BODY_ZONE_PRECISE_L_HAND), "The fixture must paint the left hand.")
	recipient.equip_to_slot_if_possible(gloves, ITEM_SLOT_GLOVES)
	GLOB.custom_sprite_salon_cooldowns.Cut()
	TEST_ASSERT(second.propose(artist), "A touched region under clothing must block finishing.")
	recipient.dropItemToGround(gloves)
	custom_sprite_apply_round_style(recipient, custom_style_package("markings", BODY_ZONE_PRECISE_L_HAND, custom_sprite_test_drawing(), null))
	TEST_ASSERT(second.propose(artist), "A touched region that changed on the body must block finishing.")

/// Counts multi-region commits, so a salon save can be shown to write once.
/datum/preferences/preferences_import_test/counting_commits
	/// commit_custom_styles() calls so far.
	var/commits = 0

/// Counts a commit.
/datum/preferences/preferences_import_test/counting_commits/commit_custom_styles(list/packages, slot, list/rotate_keys, reject_pending_hair = FALSE, reject_pending_markings = FALSE)
	commits++
	return ..()

/// Accepting permanently saves only the touched regions, in one write, rotating only their previous styles.
/datum/unit_test/custom_sprite_salon/permanent_regions/Run()
	setup_players()
	var/datum/client_interface/player = recipient.mock_client
	var/datum/preferences/preferences_import_test/counting_commits/preferences = allocate(/datum/preferences/preferences_import_test/counting_commits, player)
	player.prefs = preferences
	GLOB.preferences_datums[recipient.ckey] = preferences
	recipient.real_name = preferences.read_preference(/datum/preference/name/real_name)
	recipient.mind_initialize()
	recipient.mind.original_character_slot_index = preferences.default_slot
	var/list/leg = preferences.custom_style_saved_package("markings", BODY_ZONE_R_LEG)
	var/datum/custom_sprite_salon/test/session = new(machine, artist, recipient, "markings")
	TEST_ASSERT(paint_region(session, BODY_ZONE_L_ARM), "The fixture must paint the left arm.")
	TEST_ASSERT(paint_region(session, BODY_ZONE_R_ARM), "The fixture must paint the right arm.")
	var/error = session.propose(artist)
	TEST_ASSERT(!error, "Two touched regions must be proposable: [error]")
	var/token = session.proposal["token"]
	session.accept(recipient, token, save_permanently = TRUE)
	TEST_ASSERT(session.complete_application(token), "The approved regions must apply.")
	TEST_ASSERT(preferences.commits == 1, "Saving permanently must write every touched region in one commit: [preferences.commits]")
	for(var/zone in list(BODY_ZONE_L_ARM, BODY_ZONE_R_ARM))
		TEST_ASSERT(preferences.custom_limb_markings?[zone], "Saving permanently must save the touched [zone].")
		TEST_ASSERT(preferences.custom_style_previous_package("markings", zone), "Saving permanently must keep the replaced [zone] as its previous style.")
	TEST_ASSERT(custom_style_package_hash(preferences.custom_style_saved_package("markings", BODY_ZONE_R_LEG)) == custom_style_package_hash(leg), "Untouched regions must stay as saved.")
	TEST_ASSERT(!preferences.custom_style_previous_package("markings", BODY_ZONE_R_LEG), "Untouched regions must not rotate.")

/// Restoring one region brings back only its previous look, and restoring the whole body swaps every region with history, awarding nothing.
/datum/unit_test/custom_sprite_salon/restore_regions/Run()
	setup_players()
	var/arm_key = custom_style_key("markings", BODY_ZONE_L_ARM)
	var/leg_key = custom_style_key("markings", BODY_ZONE_R_LEG)
	var/list/before = custom_sprite_live_packages(recipient, "markings")
	var/datum/custom_sprite_salon/test/session = new(machine, artist, recipient, "markings")
	TEST_ASSERT(!(!paint_region(session, BODY_ZONE_L_ARM) || !paint_region(session, BODY_ZONE_R_LEG)), "The fixture must paint the left arm and right leg.")
	session.propose(artist)
	var/token = session.proposal["token"]
	session.accept(recipient, token)
	TEST_ASSERT(session.complete_application(token), "The fixture tattoo must apply.")
	var/list/tattooed = custom_sprite_live_packages(recipient, "markings")
	var/list/previous = custom_sprite_salon_previous(recipient, "markings")
	TEST_ASSERT(!(length(previous) != 2 || !previous[arm_key] || !previous[leg_key]), "Both applied regions must have a previous look to restore.")
	GLOB.custom_sprite_salon_cooldowns.Cut()
	var/datum/custom_sprite_salon/test/one = new(machine, artist, recipient, "markings", custom_sprite_salon_previous(recipient, "markings", list(arm_key)))
	var/error = one.propose(artist)
	TEST_ASSERT(!error, "Restoring one region must open the mirror: [error]")
	token = one.proposal["token"]
	TEST_ASSERT(!(!one.accept(recipient, token) || !one.complete_application(token)), "The one-region restoration must apply.")
	var/list/after = custom_sprite_live_packages(recipient, "markings")
	TEST_ASSERT(custom_style_package_hash(after[arm_key]) == custom_style_package_hash(before[arm_key]), "The chosen region must get its previous look back.")
	TEST_ASSERT(custom_style_package_hash(after[leg_key]) == custom_style_package_hash(tattooed[leg_key]), "Regions not chosen must keep their tattoo.")
	TEST_ASSERT(!length(one.awards), "Restorations award nothing.")
	GLOB.custom_sprite_salon_cooldowns.Cut()
	var/datum/custom_sprite_salon/test/whole = new(machine, artist, recipient, "markings", custom_sprite_salon_previous(recipient, "markings", list(arm_key, leg_key)))
	error = whole.propose(artist)
	TEST_ASSERT(!error, "Restoring the whole body must open the mirror: [error]")
	token = whole.proposal["token"]
	TEST_ASSERT(!(!whole.accept(recipient, token) || !whole.complete_application(token)), "The whole-body restoration must apply.")
	after = custom_sprite_live_packages(recipient, "markings")
	TEST_ASSERT(!(custom_style_package_hash(after[arm_key]) != custom_style_package_hash(tattooed[arm_key]) || custom_style_package_hash(after[leg_key]) != custom_style_package_hash(before[leg_key])), "A whole-body restoration must swap every region with history.")

/// Gloves grey the hands out the moment they go on and free them when they come off. Drafted paint under them stays.
/datum/unit_test/custom_sprite_salon/live_coverage/Run()
	setup_players()
	var/datum/custom_sprite_salon/test/session = new(machine, artist, recipient, "markings")
	var/datum/custom_sprite_editor/markings/canvas = session.editor
	var/list/locked = canvas.locked_regions()
	TEST_ASSERT(!length(locked), "An undressed recipient has nothing locked: [json_encode(locked)]")
	TEST_ASSERT(paint_region(session, BODY_ZONE_PRECISE_L_HAND), "The fixture must paint the left hand.")
	var/list/point = custom_sprite_test_region_pixel(canvas, BODY_ZONE_PRECISE_L_HAND)
	var/list/frame = canvas.workspace.layers[1]["data"]["2"]
	var/painted = frame[point[2] + 1][point[1] + 1]
	var/obj/item/clothing/gloves/gloves = allocate(/obj/item/clothing/gloves/color/black)
	recipient.equip_to_slot_if_possible(gloves, ITEM_SLOT_GLOVES)
	locked = canvas.locked_regions()
	TEST_ASSERT(!(!locked[BODY_ZONE_PRECISE_L_HAND] || !locked[BODY_ZONE_PRECISE_R_HAND] || locked[BODY_ZONE_L_ARM]), "Gloves must lock both hands and nothing else: [json_encode(locked)]")
	TEST_ASSERT(!canvas.workspace.is_point_allowed(point[1], point[2], "2"), "Putting gloves on must lock the hand at once.")
	var/list/mask = canvas.workspace.draw_mask["2"]
	TEST_ASSERT(copytext(mask[point[2] + 1], point[1] + 1, point[1] + 2) == "0", "A covered region must be shaded on the canvas.")
	frame = canvas.workspace.layers[1]["data"]["2"]
	TEST_ASSERT(frame[point[2] + 1][point[1] + 1] == painted, "Drafted paint under clothing must be kept.")
	TEST_ASSERT(session.propose(artist), "The covered, touched hand must block finishing.")
	// A whole-body import skips the covered hand.
	var/list/arm_point = custom_sprite_test_region_pixel(canvas, BODY_ZONE_L_ARM)
	var/list/regions = list(BODY_ZONE_PRECISE_L_HAND = custom_style_package("markings", BODY_ZONE_PRECISE_L_HAND, custom_sprite_test_front_drawing(point, "#123456"), null), BODY_ZONE_L_ARM = custom_style_package("markings", BODY_ZONE_L_ARM, custom_sprite_test_front_drawing(arm_point, "#123456"), null))
	TEST_ASSERT(canvas.show_region_candidate(regions, "import"), "An import must preview around a covered region: [canvas.transfer_error]")
	TEST_ASSERT(length(canvas.candidate["skipped"]) == 1, "The preview must list the covered hand as skipped.")
	TEST_ASSERT(canvas.apply_candidate(), "The rest of the import must apply: [canvas.transfer_error]")
	canvas.draft_changed()
	// Undo is the artist's own history, even across a covered region; finishing still never applies one.
	canvas.workspace.undo(2)
	canvas.draft_changed()
	var/list/results = canvas.region_results()
	var/list/hand = results[BODY_ZONE_PRECISE_L_HAND]
	TEST_ASSERT(!hand["changed"], "Undo may take back a stroke on a covered region.")
	TEST_ASSERT(session.propose(artist), "With the covered stroke undone, nothing is left to propose.")
	recipient.dropItemToGround(gloves)
	TEST_ASSERT(canvas.workspace.is_point_allowed(point[1], point[2], "2"), "Taking the gloves off must unlock the hand at once.")

/// A body change keeps the canvas's regions, and a missing, replaced or husked limb locks its region and blocks finishing when touched.
/datum/unit_test/custom_sprite_salon/body_changes/Run()
	setup_players()
	var/datum/custom_sprite_salon/test/session = new(machine, artist, recipient, "markings")
	var/datum/custom_sprite_editor/markings/canvas = session.editor
	var/zones = json_encode(canvas.region_zones)
	var/list/map = canvas.region_map
	TEST_ASSERT(paint_region(session, BODY_ZONE_L_ARM), "The fixture must paint the left arm.")
	var/list/point = custom_sprite_test_region_pixel(canvas, BODY_ZONE_L_ARM)
	var/list/frame = canvas.workspace.layers[1]["data"]["2"]
	var/painted = frame[point[2] + 1][point[1] + 1]
	var/obj/item/bodypart/arm = recipient.get_bodypart(BODY_ZONE_L_ARM)
	arm.drop_limb(TRUE)
	allocated += arm
	if(session.dress_timer)
		deltimer(session.dress_timer)
	session.rebuild_preview_body = TRUE
	session.refresh_editor_body()
	TEST_ASSERT(!(json_encode(canvas.region_zones) != zones || canvas.region_map != map), "A body change must keep the canvas's regions, so paint never changes region.")
	var/list/locked = canvas.locked_regions()
	TEST_ASSERT(!(!locked[BODY_ZONE_L_ARM] || !locked[BODY_ZONE_PRECISE_L_HAND]), "A missing arm must lock its region and its hand's: [json_encode(locked)]")
	frame = canvas.workspace.layers[1]["data"]["2"]
	TEST_ASSERT(frame[point[2] + 1][point[1] + 1] == painted, "Paint drafted on a missing arm must be kept.")
	TEST_ASSERT(session.propose(artist), "A touched region that's gone must block finishing.")
	var/obj/item/bodypart/arm/left/replacement = allocate(/obj/item/bodypart/arm/left)
	replacement.replace_limb(recipient)
	locked = canvas.locked_regions()
	TEST_ASSERT(locked[BODY_ZONE_L_ARM], "A different arm must keep the region locked: [json_encode(locked)]")
	TEST_ASSERT(session.propose(artist), "A touched region on a replaced arm must block finishing.")
	var/obj/item/bodypart/right_arm = recipient.get_bodypart(BODY_ZONE_R_ARM)
	right_arm.is_husked = TRUE
	locked = canvas.locked_regions()
	TEST_ASSERT(!(!locked[BODY_ZONE_R_ARM] || !locked[BODY_ZONE_PRECISE_R_HAND]), "A husked arm must lock its region and its hand's: [json_encode(locked)]")

/// Whether anything the artist's pictures are drawn from holds a body part.
/datum/unit_test/custom_sprite_salon/proc/window_draws(datum/custom_sprite_editor/markings/canvas, slot)
	canvas.view_slice_recipes()
	for(var/mutable_appearance/drawn as anything in drawn_appearances(list(canvas.guide_appearance, canvas.paintless_look)))
		if(drawn.name == drawn_part_name(slot))
			return TRUE
	return FALSE

/// A part is tattooed and restored like a limb. A genital also needs both players' ERP preference, and without it no window or list of the artist's shows it.
/datum/unit_test/custom_sprite_salon/parts/Run()
	setup_players()
	var/list/datum/preferences/both = list()
	for(var/mob/living/carbon/human/player as anything in list(artist, recipient))
		var/datum/preferences/own = allocate(/datum/preferences/preferences_import_test, player.mock_client)
		GLOB.preferences_datums[player.ckey] = own
		both += own
	var/color = "#12ab34"
	recipient.dna.features["breasts_size"] = 5
	recipient.dna.custom_limb_markings = list(ORGAN_SLOT_BREASTS = custom_sprite_test_solid_drawing(ORGAN_SLOT_BREASTS, color))
	recipient.sync_custom_sprite_appearance()
	custom_sprite_test_parts(recipient, list(FEATURE_SNOUT = /datum/sprite_accessory/snouts/mammal/bigbeak::name, FEATURE_BREASTS = /datum/sprite_accessory/genital/breasts/pair::name))
	var/obj/item/organ/genital/breasts/breasts = recipient.get_organ_slot(ORGAN_SLOT_BREASTS)
	TEST_ASSERT(breasts, "The fixture needs real breasts.")
	recipient.underwear = "Nude"
	recipient.undershirt = "Nude"
	recipient.bra = "Nude"
	breasts.visibility_preference = GENITAL_HIDDEN_BY_CLOTHES
	recipient.update_body()
	TEST_ASSERT(custom_sprite_test_color_shown(recipient, color), "The recipient must show painted breasts.")

	var/datum/custom_sprite_salon/test/session = new(machine, artist, recipient, "markings")
	var/datum/custom_sprite_editor/markings/canvas = session.editor
	TEST_ASSERT(ORGAN_SLOT_EXTERNAL_SNOUT in canvas.region_zones, "The snout must have a region.")
	TEST_ASSERT(!(ORGAN_SLOT_BREASTS in canvas.region_zones), "Breasts must have no region without both players' ERP preference.")
	TEST_ASSERT(!window_draws(canvas, ORGAN_SLOT_BREASTS), "The artist's window must not draw what they may not see.")
	TEST_ASSERT(!findtext(canvas.composed_recipe("2"), color), "The artist's window must not draw its paint either.")
	qdel(session)
	GLOB.custom_sprite_salon_cooldowns.Cut()

	for(var/datum/preferences/own as anything in both)
		own.write_preference(GLOB.preference_entries[/datum/preference/toggle/master_erp_preferences], TRUE)
		own.write_preference(GLOB.preference_entries[/datum/preference/toggle/erp], TRUE)
	session = new(machine, artist, recipient, "markings")
	canvas = session.editor
	TEST_ASSERT(ORGAN_SLOT_BREASTS in canvas.region_zones, "With both players' ERP preference, bare breasts must have a region.")
	TEST_ASSERT(window_draws(canvas, ORGAN_SLOT_BREASTS) && findtext(canvas.composed_recipe("2"), color), "The artist's window must draw them then, with their paint.")
	TEST_ASSERT(paint_region(session, ORGAN_SLOT_BREASTS) && paint_region(session, ORGAN_SLOT_EXTERNAL_SNOUT), "Both parts must take paint.")
	var/list/keys = list(custom_style_key("markings", ORGAN_SLOT_EXTERNAL_SNOUT), custom_style_key("markings", ORGAN_SLOT_BREASTS))

	// Either player can turn ERP off during the work.
	for(var/datum/preferences/own as anything in both)
		own.write_preference(GLOB.preference_entries[/datum/preference/toggle/erp], FALSE)
		TEST_ASSERT(canvas.ui_data(artist)["lockedRegions"][ORGAN_SLOT_BREASTS], "Turning ERP off must lock the breasts at once.")
		TEST_ASSERT(!(ORGAN_SLOT_BREASTS in canvas.body_zones()), "Exports must leave them out at once.")
		canvas.rebuild_resources()
		canvas.workspace.undo(10)
		TEST_ASSERT(!(ORGAN_SLOT_BREASTS in canvas.region_zones) && !window_draws(canvas, ORGAN_SLOT_BREASTS) && !findtext(canvas.composed_recipe("2"), color), "They must leave the artist's window, and undo must not bring them back.")
		TEST_ASSERT_EQUAL(json_encode(assoc_to_keys(session.proposed_packages())), json_encode(list(keys[1])), "The rest of the work must stay possible to finish.")
		own.write_preference(GLOB.preference_entries[/datum/preference/toggle/erp], TRUE)
		canvas.ui_data(artist)
		canvas.rebuild_resources()
		TEST_ASSERT_EQUAL(json_encode(sort_list(assoc_to_keys(session.proposed_packages()))), json_encode(sort_list(keys)), "With ERP on again, the breasts must come back with their drafted paint.")

	// A window opened again soon has its new body one fire before its pictures, and ERP can go off between the two.
	TEST_ASSERT(custom_sprite_test_finish_work(canvas), "The salon editor did not finish its deferred work.")
	canvas.ui_close(artist)
	canvas.request_rebuild()
	COOLDOWN_RESET(canvas.preferences.custom_sprite_pace, spacing)
	canvas.run_deferred_work()
	TEST_ASSERT(canvas.pending_body && !canvas.resources_ready, "The body must be made before the pictures.")
	both[1].write_preference(GLOB.preference_entries[/datum/preference/toggle/erp], FALSE)
	canvas.run_deferred_work()
	TEST_ASSERT(!canvas.resources_ready || !window_draws(canvas, ORGAN_SLOT_BREASTS), "A waiting body with what the artist may no longer see must not be drawn.")
	TEST_ASSERT(custom_sprite_test_finish_work(canvas), "The salon editor did not finish its deferred work.")
	TEST_ASSERT(canvas.resources_ready && !window_draws(canvas, ORGAN_SLOT_BREASTS), "The window must open without what the artist may no longer see.")
	both[1].write_preference(GLOB.preference_entries[/datum/preference/toggle/erp], TRUE)
	canvas.ui_data(artist)
	TEST_ASSERT(custom_sprite_test_finish_work(canvas), "The salon editor did not finish its deferred work.")

	var/obj/item/clothing/under/uniform = allocate(/obj/item/clothing/under/color/grey)
	recipient.equip_to_slot_if_possible(uniform, ITEM_SLOT_ICLOTHING)
	TEST_ASSERT(canvas.locked_regions()[ORGAN_SLOT_BREASTS], "Clothes over the breasts must lock them.")
	TEST_ASSERT(session.propose(artist), "A touched part that's covered must block finishing.")
	recipient.dropItemToGround(uniform)
	var/list/before = custom_sprite_live_packages(recipient, "markings")
	var/error = session.propose(artist)
	TEST_ASSERT(!error, "Bare again, the work must open the mirror: [error]")
	var/token = session.proposal["token"]
	TEST_ASSERT(session.accept(recipient, token) && session.complete_application(token), "The tattoo must apply.")
	var/list/after = custom_sprite_live_packages(recipient, "markings")
	for(var/key in keys)
		TEST_ASSERT(custom_style_package_hash(after[key]) != custom_style_package_hash(before[key]), "[key] must wear the new paint.")
	TEST_ASSERT_EQUAL(json_encode(assoc_to_keys(custom_sprite_salon_previous(recipient, "markings", null, artist))), json_encode(keys), "Both parts must have a previous look to restore.")
	for(var/toggle in list(/datum/preference/toggle/erp, /datum/preference/toggle/character_overlay/breasts))
		both[1].write_preference(GLOB.preference_entries[toggle], FALSE)
		TEST_ASSERT_EQUAL(json_encode(assoc_to_keys(custom_sprite_salon_previous(recipient, "markings", null, artist))), json_encode(list(keys[1])), "An artist who may not see the breasts must not be offered their previous look: [toggle].")
		both[1].write_preference(GLOB.preference_entries[toggle], TRUE)

/// Genitals the artist may not see give the window no Parts button either.
/datum/unit_test/custom_sprite_salon/unseen_parts_button/Run()
	setup_players()
	recipient.dna.features["breasts_size"] = 5
	custom_sprite_test_parts(recipient, list(FEATURE_BREASTS = /datum/sprite_accessory/genital/breasts/pair::name))
	TEST_ASSERT(recipient.get_organ_slot(ORGAN_SLOT_BREASTS), "The fixture needs real breasts.")
	var/datum/custom_sprite_salon/test/session = new(machine, artist, recipient, "markings")
	TEST_ASSERT(!session.editor.can_hide_parts(), "The button must not tell of breasts the artist may not see.")
	qdel(session)
	GLOB.custom_sprite_salon_cooldowns.Cut()
	custom_sprite_test_parts(recipient, list(FEATURE_SNOUT = /datum/sprite_accessory/snouts/mammal/bigbeak::name))
	session = new(machine, artist, recipient, "markings")
	TEST_ASSERT(session.editor.can_hide_parts(), "A part that shows must give the window its button.")

/// Restoring the whole body leaves out regions that can't be worked on right now, and restores the rest.
/datum/unit_test/custom_sprite_salon/restore_covered/Run()
	setup_players()
	var/arm_key = custom_style_key("markings", BODY_ZONE_L_ARM)
	var/hand_key = custom_style_key("markings", BODY_ZONE_PRECISE_L_HAND)
	var/list/history = list()
	history[arm_key] = custom_sprite_live_package(recipient, "markings", BODY_ZONE_L_ARM)
	history[hand_key] = custom_sprite_live_package(recipient, "markings", BODY_ZONE_PRECISE_L_HAND)
	recipient.custom_sprite_round_history = history
	custom_sprite_apply_round_style(recipient, custom_style_package("markings", BODY_ZONE_L_ARM, custom_sprite_test_drawing(), null))
	custom_sprite_apply_round_style(recipient, custom_style_package("markings", BODY_ZONE_PRECISE_L_HAND, custom_sprite_test_drawing(), null))
	var/obj/item/clothing/gloves/gloves = allocate(/obj/item/clothing/gloves/color/black)
	recipient.equip_to_slot_if_possible(gloves, ITEM_SLOT_GLOVES)
	custom_sprite_salon_start_restore(machine, artist, recipient, "markings")
	var/datum/custom_sprite_salon/session = GLOB.custom_sprite_salon_restorations[artist.ckey]
	TEST_ASSERT(session?.proposal, "Restoring the whole body must go ahead without the covered hand.")
	TEST_ASSERT(json_encode(assoc_to_keys(session.proposal["packages"])) == json_encode(list(arm_key)), "Only the uncovered region may be restored: [json_encode(assoc_to_keys(session.proposal["packages"]))]")
	qdel(session)
	GLOB.custom_sprite_salon_cooldowns.Cut()
	custom_sprite_salon_start_restore(machine, artist, recipient, "markings", list(hand_key))
	TEST_ASSERT(!GLOB.custom_sprite_salon_restorations[artist.ckey], "Restoring only a covered region must be refused.")

/// Covering a region stops its base markings changing too, such as a recolour that waited on the colour picker.
/datum/unit_test/custom_sprite_salon/covered_markings/Run()
	setup_players()
	var/datum/custom_sprite_salon/test/session = new(machine, artist, recipient, "markings")
	var/datum/custom_sprite_editor/markings/canvas = session.editor
	var/name = GLOB.body_markings_per_limb[BODY_ZONE_CHEST][1]
	TEST_ASSERT(canvas.write_region_marking(BODY_ZONE_CHEST, null, name, "#112233"), "The fixture must give the torso a base marking.")
	var/obj/item/clothing/under/uniform = allocate(/obj/item/clothing/under/color/grey)
	recipient.equip_to_slot_if_possible(uniform, ITEM_SLOT_ICLOTHING)
	TEST_ASSERT(!canvas.write_region_marking(BODY_ZONE_CHEST, 1, name, "#445566"), "A covered torso must refuse a base-marking recolour.")
	var/list/entries = canvas.workspace.markings_context[BODY_ZONE_CHEST]
	var/list/entry = entries[1]
	TEST_ASSERT(entry["color"] == "#112233", "The torso's drafted base marking must stay as it was: [entry["color"]]")

/// Only the artist may act on either salon editor, an edit withdraws the recipient's approval, and a detached salon editor refuses everything rather than saving preferences.
/datum/unit_test/custom_sprite_salon/shared_editor_context/Run()
	setup_players()
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, artist.mock_client)
	GLOB.preferences_datums[artist.ckey] = preferences
	for(var/target in list("hair", "markings"))
		var/obj/item/tool = target == "hair" ? scissors : machine
		var/datum/custom_sprite_salon/test/session = new(tool, artist, recipient, target, null)
		var/datum/custom_sprite_editor/editor = session.editor
		TEST_ASSERT(editor.can_edit(artist) && !editor.can_edit(recipient), "Only the artist may act on either salon editor")
		TEST_ASSERT(target == "hair" ? paint(session) : paint_region(session, BODY_ZONE_CHEST), "Each salon context needs a changed draft")
		TEST_ASSERT(!session.propose(artist) && session.proposal, "The changed draft must be submitted for recipient approval")
		editor.draft_changed()
		TEST_ASSERT(!session.proposal && !session.mirror && session.state == "drafting", "An edit must withdraw the recipient's previous approval")
		var/saved = json_encode(preferences.custom_sprite_savefile?.get_entry())
		var/save_revision = editor.save_revision
		editor.session = null
		TEST_ASSERT(!editor.can_edit(artist), "A detached salon editor must refuse its former artist")
		TEST_ASSERT(!editor.context_act("saveDraft", list(), artist), "A detached salon editor must never fall through to preference saving")
		TEST_ASSERT(!editor.context_act("save", list(), artist), "A detached salon editor must never finish a preferences editor")
		TEST_ASSERT(!QDELETED(editor) && editor.save_revision == save_revision, "Rejected detached actions must leave the draft alive and unacknowledged")
		TEST_ASSERT_EQUAL(json_encode(preferences.custom_sprite_savefile?.get_entry()), saved, "Detached actions must leave the artist's saved character untouched")
		editor.session = session
		qdel(session)
		GLOB.custom_sprite_salon_cooldowns.Cut()
