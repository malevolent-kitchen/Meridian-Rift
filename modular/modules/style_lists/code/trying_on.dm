/// The most styles a page can ask for at once.
#define STYLES_AT_ONCE 24
/// The longest a batch of styles waits to be drawn.
#define STYLES_TIMEOUT (15 SECONDS)

/datum/preference
	/// Whether the character can try on what this preference's list in character setup has.
	var/can_try_on = FALSE
	/// What the character wears while the list is open, a PREVIEW_PREF. Null if any outfit will do.
	var/style_outfit
	/// Where the styles are, for ones worn under clothes: what covers it comes off while the list is open.
	var/style_area = NONE

/datum/preference/choiced
	can_try_on = TRUE
	/// Whether apply_to_human() is all it takes to change the style of a body that's dressed; see restyle().
	var/restyles = FALSE

/datum/preferences
	/// The list of styles open in character setup.
	var/datum/preference/open_style_list
	/// Preferences a style being tried on stands in for, while the spare body is dressed: type -> value. Never saved or sent.
	var/list/tried_on

/datum/controller/subsystem/character_preview
	/// Players with styles to draw on their character, oldest first.
	var/list/tries = list()
	/// The body styles are tried on.
	var/mob/living/carbon/human/dummy/spare_body
	/// Whose look it's dressed in, and for which list, so the next style of that list is all it has to change.
	var/spare_body_look

/// Returns the spare body for someone to dress. Whoever had it has to dress it from the start again.
/datum/controller/subsystem/character_preview/proc/take_spare_body()
	RETURN_TYPE(/mob/living/carbon/human/dummy)
	spare_body_look = null
	if(QDELETED(spare_body))
		spare_body = new
	return spare_body

/**
 * What character setup's lists of styles need: the pictures of the styles, and the character in the ones near the pointer.
 *
 * A style is tried on by a spare body, so neither the character nor the drawing the page has of it changes. The page asks
 * for the style under the pointer and those around it, so the next one is there before the pointer is. They are drawn when
 * SScharacter_preview has nothing else to do, as many at once as fit in the tick, and what the page asks for next takes the
 * place of those that wait.
 */
/datum/preference_middleware/style_lists
	action_delegations = list(
		"style_pictures" = PROC_REF(send_pictures),
		"open_style_list" = PROC_REF(open_list),
		"try_styles" = PROC_REF(try_styles),
	)
	/// Styles of the open list to draw, in that order.
	var/list/wanted
	/// Set while some are being drawn.
	var/drawing = FALSE
	/// Numbers the character apart from its style in the open list. Styles tried on stay good for as long as it's the same.
	var/look
	/// Every drawing of that look, whatever the style: preview_key -> TRUE.
	var/list/look_drawings = list()
	/// The styles tried on over it so far, which the page has or is about to get.
	var/list/look_styles = list()

/datum/preference_middleware/style_lists/Destroy()
	SScharacter_preview.tries -= src
	SScharacter_preview.spare_body_look = null
	return ..()

/datum/preference_middleware/style_lists/proc/send_pictures(list/params, mob/user)
	var/datum/preference/choiced/preference = GLOB.preference_entries_by_key[params["preference"]]
	if(!istype(preference) || !preference.style_sheet)
		return FALSE
	if(preference.style_sheet == /datum/asset/spritesheet_batched/part_styles/erp && (CONFIG_GET(flag/disable_erp_preferences) || !preferences.read_preference(/datum/preference/toggle/master_erp_preferences)))
		return FALSE
	// If the sheet does not exist yet, make it here in small steps.
	// send_page_sheet() makes a missing sheet in one step, and that freezes the server.
	var/datum/asset/spritesheet_batched/sheet = load_asset_datum(preference.style_sheet)
	sheet.realize_spritesheets(yield = TRUE)
	return send_page_sheet(preference.style_sheet, user)

/// The page opens a list, or closes it without one. The character takes off what would hide its styles until it closes.
/datum/preference_middleware/style_lists/proc/open_list(list/params, mob/user)
	var/datum/preference/preference = GLOB.preference_entries_by_key[params["preference"]]
	if(!preference?.can_try_on || preference.savefile_identifier != PREFERENCE_CHARACTER || !preference.should_update_preview)
		preference = null
	var/old_outfit = preferences.preview_outfit()
	var/old_area = preferences.open_style_list?.style_area || NONE
	preferences.open_style_list = preference
	wanted = null
	look_styles = list()
	look_drawings = list()
	var/drawn = preferences.preview_drawing?.preview_key
	if(drawn)
		look_drawings[drawn] = TRUE
	if(preferences.preview_outfit() != old_outfit || (preference?.style_area || NONE) != old_area)
		preferences.character_preview_view?.update_body()
	return FALSE

/datum/preference_middleware/style_lists/proc/try_styles(list/params, mob/user)
	var/list/styles = params["styles"]
	if(!islist(styles) || !preferences.open_style_list)
		return FALSE
	styles = styles.Copy(1, min(length(styles), STYLES_AT_ONCE) + 1)
	wanted = preferences.open_style_list.styles_to_try(styles, preferences) - look_styles
	if(length(wanted) && !drawing)
		SScharacter_preview.tries |= src
	return FALSE

/// Says whether the character's new drawing is the same look in another style, and draws the styles that waited for it.
/datum/preference_middleware/style_lists/add_preview_answer(list/update)
	var/list/drawn = preferences.preview_drawing.preview
	if(drawn && isnull(drawn["look"]))
		var/key = preferences.preview_drawing.preview_key
		if(!look_drawings[key])
			look_drawings = list()
			look_styles = list()
			look = drawn["id"]
		look_drawings[key] = TRUE
		drawn["look"] = look
	if(length(wanted) && !drawing)
		SScharacter_preview.tries |= src

/// Draws the styles that wait, as many as fit within `limit` of the tick and at least one.
/datum/preference_middleware/style_lists/proc/draw_wanted(limit)
	// It goes on once the character's own drawing is there.
	if(preferences?.preview_drawing?.change_waiting())
		return
	drawing = TRUE
	try
		draw_batch(limit)
	catch(var/exception/error)
		drawing = FALSE
		throw error
	drawing = FALSE
	if(length(wanted))
		SScharacter_preview.tries |= src

/datum/preference_middleware/style_lists/proc/draw_batch(limit)
	var/datum/preference_middleware/character_preview/preview = preferences?.preview_drawing
	var/datum/preference/preference = preferences?.open_style_list
	if(!preview?.preview || !preference)
		wanted = null
		return
	var/generation = preview.window_generation
	var/drawn_look = look
	var/list/walks = list()
	var/spent = 0
	while(length(wanted) && (!spent || TICK_USAGE + spent <= limit))
		var/started = TICK_USAGE
		var/style = wanted[1]
		wanted.Cut(1, 2)
		look_styles += style
		var/mob/living/carbon/human/dummy/body = dress_spare_body(style)
		if(body)
			var/list/walk = character_preview_walk(body, preview.lights_off, animate = TRUE)
			walk["species"] = body.dna.species.id
			walk["effects"] = character_preview_effects(body, walk["height"], walk["y"])
			walks[style] = walk
		spent = TICK_USAGE - started
	if(!length(walks))
		return
	var/list/looks = list()
	var/list/done = list()
	for(var/style, walk in walks)
		INVOKE_ASYNC(src, PROC_REF(draw_style), preview, style, walk, looks, done, look_drawings)
	var/give_up = world.time + STYLES_TIMEOUT
	UNTIL(length(done) == length(walks) || world.time > give_up)
	if(preview.session_over(generation) || drawn_look != look || preference != preferences.open_style_list)
		return
	preview.send_preview_update(list("character_preview_tried" = list("look" = look, "preference" = preference.savefile_key, "looks" = looks)))

/// Draws one style of a batch into `looks`, and adds it to `done` whether it could be drawn or not. `drawings` is the
/// look_drawings of the look it was dressed in, which the character may have changed since.
/datum/preference_middleware/style_lists/proc/draw_style(datum/preference_middleware/character_preview/preview, style, list/walk, list/looks, list/done, list/drawings)
	var/list/drawn = preview.draw_preview(walk)
	done += style
	preview.forget_unshown(drawn?["name"])
	if(drawn?["height"] != walk["height"])
		return
	looks[style] = drawn + walk["effects"]
	// A character who picks a style has the rest of its list to try on as before. One who picks a loadout item doesn't:
	// what they try on next goes with that item.
	if(istype(preferences.open_style_list, /datum/preference/choiced))
		drawings[preview.look_key(drawn["name"], walk["species"], walk["effects"])] = TRUE

/// Makes the spare body this character in a style of the open list, and returns it, or null if the character can't have it.
/datum/preference_middleware/style_lists/proc/dress_spare_body(style)
	var/datum/preference/preference = preferences.open_style_list
	var/body_look = "[REF(src)] [look] [preference.type]"
	var/dressed = !QDELETED(SScharacter_preview.spare_body) && SScharacter_preview.spare_body_look == body_look
	var/mob/living/carbon/human/dummy/body = SScharacter_preview.take_spare_body()
	var/atom/movable/screen/map_view/char_preview/view = preferences.character_preview_view
	var/rendered
	try
		preferences.tried_on = preference.try_on(style, preferences)
		if(dressed && preference.restyle(body, style, preferences))
			body.update_body(is_creating = TRUE)
			rendered = TRUE
		else if(style == SPRITE_ACCESSORY_NONE || preference.is_applicable(preferences))
			body.wipe_state()
			rendered = preferences.render_new_preview_appearance(body, isnull(view) || view.show_job_clothes)
	catch(var/exception/error)
		preferences.tried_on = null
		throw error
	preferences.tried_on = null
	// A silicon job's preview is an image of its own.
	if(!rendered || isimage(rendered))
		return null
	SScharacter_preview.spare_body_look = body_look
	return body

/// Returns those of `styles` that this preference's list has.
/datum/preference/proc/styles_to_try(list/styles, datum/preferences/preferences)
	return list()

/datum/preference/choiced/styles_to_try(list/styles, datum/preferences/preferences)
	return styles & get_choices()

/// Returns the preferences to change while the spare body is dressed in a style, as type -> value.
/datum/preference/proc/try_on(style, datum/preferences/preferences)
	return list((type) = style)

/datum/preference/choiced/mutant_choice/try_on(style, datum/preferences/preferences)
	. = ..()
	// A part that's off comes on with its style, and None takes it off.
	if(type_to_check)
		.[type_to_check] = style != SPRITE_ACCESSORY_NONE

/**
 * Puts another style on a body that's dressed as the character, which takes a tenth of the time that dressing it does.
 * Returns FALSE if the body has to be dressed again for it: what this makes must look exactly as that would.
 */
/datum/preference/proc/restyle(mob/living/carbon/human/body, style, datum/preferences/preferences)
	return FALSE

/datum/preference/choiced/restyle(mob/living/carbon/human/body, style, datum/preferences/preferences)
	if(restyles)
		apply_to_human(body, style, preferences)
	return restyles

/// With the Smooth-Headed quirk the hair is a wig, made with its style.
/datum/preference/choiced/hairstyle/restyle(mob/living/carbon/human/body, style, datum/preferences/preferences)
	return !body.has_quirk(/datum/quirk/item_quirk/bald) && ..()

/datum/preference/choiced/mutant_choice/restyle(mob/living/carbon/human/body, style, datum/preferences/preferences)
	return body.restyle_part(relevant_mutant_bodypart, style)

/// A taur body comes with its own tail, and changes how clothes fit.
/datum/preference/choiced/mutant_choice/taur/restyle(mob/living/carbon/human/body, style, datum/preferences/preferences)
	return FALSE

/datum/preference/choiced/body_hair/restyle(mob/living/carbon/human/body, style, datum/preferences/preferences)
	return body.restyle_part(feature_key, style)

/// Changes the style of a part the body has, if the same kind of organ has both.
/mob/living/carbon/human/proc/restyle_part(part_key, style)
	var/datum/sprite_accessory/accessory = SSaccessories.sprite_accessories[part_key][style]
	var/obj/item/organ/organ_type = accessory?.factual ? accessory.organ_type : null
	var/obj/item/organ/organ = organ_type && get_organ_slot(initial(organ_type.slot))
	var/datum/mutant_bodypart/part = dna.mutant_bodyparts[part_key]
	if(!part || !organ || organ.type != organ_type)
		return FALSE
	part.name = style
	organ.bodypart_overlay.set_appearance_from_name(style)
	return TRUE

/// What the preview wears: what the player picked, or what the open list of styles needs.
/datum/preferences/proc/preview_outfit()
	if(!open_style_list)
		return preview_pref
	var/outfit = open_style_list.style_outfit
	if(outfit)
		return findtext(preview_pref, outfit, 1, length(outfit) + 1) ? preview_pref : outfit
	if(!open_style_list.style_area)
		return preview_pref
	// Undressed, it has no underwear on either, and a silicon job has no body.
	var/datum/job/job = preview_pref == PREVIEW_PREF_JOB ? get_highest_priority_job() : null
	if(istype(job, /datum/job/ai) || istype(job, /datum/job/cyborg) || findtext(preview_pref, PREVIEW_PREF_NAKED, 1, length(PREVIEW_PREF_NAKED) + 1))
		return PREVIEW_PREF_UNDERWEAR
	return preview_pref

/// Dresses the preview's body in its Job or Loadout outfit.
/datum/preferences/proc/dress_preview(mob/living/carbon/human/mannequin, outfit, show_job_clothes)
	mannequin.underwear_visibility = NONE
	if(outfit == PREVIEW_PREF_LOADOUT)
		mannequin.equip_outfit_and_loadout(new /datum/outfit(), src, TRUE)
		return
	var/datum/job/no_job = SSjob.get_job_type(/datum/job/unassigned)
	var/datum/job/preview_job = get_highest_priority_job() || no_job
	mannequin.job = preview_job.title
	mannequin.dress_up_as_job(
		equipping = show_job_clothes ? preview_job : no_job,
		visual_only = TRUE,
		player_client = parent,
		consistent = TRUE,
	)

/// Takes off what covers the open list's styles. Returns TRUE if it took anything off.
/datum/preferences/proc/bare_open_list(mob/living/carbon/human/body)
	var/area = open_style_list?.style_area
	if(!area)
		return FALSE
	var/list/off = list()
	for(var/obj/item/worn as anything in body.get_equipped_items())
		if(worn.body_parts_covered & area)
			off += worn
	// What hangs from them goes too.
	if(body.w_uniform in off)
		off |= list(body.wear_id, body.belt, body.l_store, body.r_store)
	if(body.wear_suit in off)
		off |= body.s_store
	off -= null
	. = length(off) > 0
	QDEL_LIST(off)

#undef STYLES_AT_ONCE
#undef STYLES_TIMEOUT
