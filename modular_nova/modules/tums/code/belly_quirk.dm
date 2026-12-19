/// This is the master quirk that allows one to have a belly.
/datum/quirk/belly
	name = "Big Boned"
	desc = "Your midriff just stands out more than others'..."
	icon = FA_ICON_PERSON_PREGNANT
	value = 0
	mob_trait = TRAIT_PREDATORY
	gain_text = span_notice("You feel like your suit doesn't quite fit.")
	lose_text = span_notice("You feel like your suit fits again.")
	medical_record_text = "Patient's midriff is well defined." //Why does QUIRK_HIDE_FROM_SCAN not cut this from medical records too?
	quirk_flags = QUIRK_PROCESSES | QUIRK_CHANGES_APPEARANCE | QUIRK_HIDE_FROM_SCAN
	maximum_process_stat = null
	erp_quirk = TRUE
	tum_quirk = TRUE
	/// Local reference to our connected belly helper object.
	var/obj/item/belly_function/the_bwelly

// APHELION EDIT CHANGE START - One initialization path for spawn, previews and transfers.
/// The active character must still have the quirk, even if a body swap kept the original helper.
/datum/preferences/proc/belly_quirk_enabled()
	return (/datum/quirk/belly::name in all_quirks) && tums_enabled()

/datum/quirk/belly/add_unique(client/client_source)
	the_bwelly = new
	var/datum/preferences/prefs = client_source?.prefs
	if(prefs)
		// The same fixed set of fields drives live edits. In particular, zero is a valid multiplier.
		for(var/preference, field in GLOB.erp_belly_prefshelper.belly_fields)
			the_bwelly.vars[field] = prefs.read_preference(preference)
		the_bwelly.update_layer_mode(the_bwelly.layer_mode, notify = FALSE)
	else
		// Without character settings, a new helper starts invisible, silent and opted out.
		the_bwelly.sizemod = 0
		the_bwelly.sizemod_nutrition = 0
		the_bwelly.sizemod_audio = 0
		the_bwelly.pred_mode = "Never"
	attach(prefs)

/datum/quirk/belly/add(client/client_source)
	. = ..()
	// The base quirk calls add before add_unique. Transfers reuse the existing helper.
	if(!QDELETED(the_bwelly))
		attach(client_source?.prefs)

/datum/quirk/belly/proc/attach(datum/preferences/prefs)
	if(!ishuman(quirk_holder) || QDELETED(quirk_holder))
		return
	if(prefs && !prefs.belly_quirk_enabled())
		return
	the_bwelly.forceMove(quirk_holder)
	the_bwelly.apply_to_user(quirk_holder)
	the_bwelly.belly_process(0)

/datum/quirk/belly/process(seconds_per_tick)
	if(QDELETED(the_bwelly) || QDELETED(quirk_holder) || !ishuman(quirk_holder))
		return
	var/datum/client_interface/player = GET_CLIENT(quirk_holder)
	var/datum/preferences/prefs = player?.prefs
	if(the_bwelly.loc != quirk_holder || the_bwelly.lastuser != quirk_holder)
		if(the_bwelly.loc || the_bwelly.lastuser)
			detach()
		if(prefs)
			attach(prefs)
		return
	if(prefs && !prefs.belly_quirk_enabled())
		detach()
		return
	the_bwelly.belly_process(seconds_per_tick)

/// Detach the action, guests and signals even when the sprite is hidden.
/datum/quirk/belly/proc/detach()
	if(QDELETED(the_bwelly))
		return
	the_bwelly.remove_from_user(the_bwelly.lastuser)
	the_bwelly.moveToNullspace()

/datum/quirk/belly/remove()
	. = ..()
	detach()

/datum/quirk/belly/Destroy()
	. = ..()
	QDEL_NULL(the_bwelly)
// APHELION EDIT CHANGE END
