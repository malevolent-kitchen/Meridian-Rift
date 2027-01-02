/// How long drawing the character waits for a tick with room to dress it.
#define CENSOR_PREVIEW_MAX_WAIT (1 SECONDS)

/// Draws the character for the setting of their censor bars: bare, as players who hide every part see them. The page puts the
/// bars on.
/datum/preference_middleware/censor_bars
	action_delegations = list(
		"censored_character" = PROC_REF(send_character),
	)
	/// Suppress duplicate requests while this drawing waits for a tick or for iconforge.
	var/drawing_for

/datum/preference_middleware/censor_bars/proc/send_character(list/params, mob/user)
	var/datum/preference_middleware/character_preview/preview = preferences.preview_drawing
	var/id = preview?.preview?["id"]
	if(isnull(id) || id == drawing_for)
		return FALSE
	drawing_for = id
	try
		draw_character(preview, id)
	catch(var/exception/error)
		if(drawing_for == id)
			drawing_for = null
		throw error
	// A newer request may have started while this one waited.
	if(drawing_for == id)
		drawing_for = null
	return FALSE

/// Only publish a drawing for the preview that requested it, even within the same window.
/datum/preference_middleware/censor_bars/proc/draw_character(datum/preference_middleware/character_preview/preview, id)
	var/generation = preview.window_generation
	var/give_up = world.time + CENSOR_PREVIEW_MAX_WAIT
	UNTIL(SScharacter_preview.has_room(TICK_LIMIT_RUNNING) || world.time > give_up)
	if(preview.session_over(generation) || preview.preview?["id"] != id)
		return
	var/mob/living/carbon/human/dummy/body = undressed_body()
	var/color = body.bare_chest_color()
	var/mutable_appearance/look = new
	look.overlays = SScharacter_visibility.strip_overlays(body.overlays, HIDE_DRAWN_ALL) || body.overlays
	var/static/list/facings = list("south" = SOUTH, "north" = NORTH)
	var/list/walk = character_preview_walk(look, facings = facings)
	var/list/drawn = preview.draw_preview(walk)
	finish_character(preview, id, generation, drawn, color)

/// Drawing a strip can sleep. The same window may already be showing a newer character.
/datum/preference_middleware/censor_bars/proc/finish_character(datum/preference_middleware/character_preview/preview, id, generation, list/drawn, color)
	preview.forget_unshown(drawn?["name"])
	if(isnull(drawn) || preview.session_over(generation) || preview.preview?["id"] != id)
		return
	preview.send_preview_update(list("censored_character" = drawn + list("id" = id, "skin" = color)))

/// Makes the spare body this character with nothing on, and returns it.
/datum/preference_middleware/censor_bars/proc/undressed_body()
	RETURN_TYPE(/mob/living/carbon/human/dummy)
	var/mob/living/carbon/human/dummy/body = SScharacter_preview.take_spare_body()
	body.wipe_state()
	LAZYCLEARLIST(body.dna.mutant_bodyparts)
	body.underwear_visibility = UNDERWEAR_HIDE_ALL
	preferences.apply_prefs_to(body, visuals_only = TRUE)
	return body

#undef CENSOR_PREVIEW_MAX_WAIT
