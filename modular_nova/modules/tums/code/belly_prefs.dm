// APHELION EDIT ADDITION START - Tums master settings and viewer refresh
/// Read stored settings unchanged. Check both master switches before using them.
/datum/preferences/proc/tums_enabled()
	if(!read_preference(/datum/preference/toggle/erp/belly_master) || !read_preference(/datum/preference/toggle/master_erp_preferences))
		return FALSE
	return !CONFIG_GET(flag/disable_erp_preferences) && !CONFIG_GET(flag/disable_tums_preferences)

/// Recheck only this viewer when their visibility or size limit changes.
/datum/preferences/proc/refresh_belly_visibility()
	var/mob/viewer = parent?.mob
	if(QDELETED(viewer))
		return
	for(var/datum/atom_hud/alternate_appearance/erp/belly/appearance in GLOB.active_alternate_appearances)
		appearance.check_hud(viewer)

/// Prey consent is character-wide, including for characters without the quirk.
/datum/preferences/proc/leave_belly()
	var/mob/living/carbon/human/guest = parent?.mob
	if(istype(guest) && istype(guest.loc, /obj/item/belly_function))
		var/obj/item/belly_function/host = guest.loc
		host.free_target(guest)

/// A slot change replaces saved guest consent. The host's local settings stay on their body.
/datum/preference_middleware/tums/on_new_character(mob/user)
	var/mob/player = preferences.parent?.mob
	if(QDELETED(player))
		return
	if(istype(player.loc, /obj/item/belly_function) && !preferences.tums_prey_mode())
		preferences.leave_belly()
	SStgui.get_open_ui(player, GLOB.erp_belly_prefshelper)?.send_update()

/// Update active participation as well as viewing, without changing saved child settings.
/datum/preferences/proc/tums_master_changed()
	var/mob/living/carbon/human/wearer = parent?.mob
	if(istype(wearer))
		if(!tums_enabled())
			leave_belly()
		var/datum/quirk/belly/quirk = wearer.get_quirk(/datum/quirk/belly)
		quirk?.process(0)
	if(/datum/quirk/belly::name in all_quirks)
		character_preview_view?.update_body()
	refresh_belly_visibility()

/datum/preference/toggle/master_erp_preferences/apply_to_client_updated(client/client, value)
	. = ..()
	if(client?.prefs?.read_preference(/datum/preference/toggle/erp/belly_master))
		client.prefs.tums_master_changed()

/// The parent ERP deserializer would cache FALSE when loading with ERP off.
/datum/preference/toggle/erp/belly_master/deserialize(input, datum/preferences/preferences)
	return !!input

/datum/preference/toggle/erp/belly_master/apply_to_client_updated(client/client, value)
	. = ..()
	client?.prefs?.tums_master_changed()

// APHELION EDIT ADDITION END

/// Master visibility preference.  If this is off, everything else is.
/datum/preference/toggle/erp/belly_master
	savefile_key = "erp_enable_belly"

/datum/preference/toggle/erp/belly_master/is_accessible(datum/preferences/preferences)
	if (!..(preferences))
		return FALSE

	if(CONFIG_GET(flag/disable_tums_preferences))
		return FALSE

	return TRUE

/// Belly sprite visibility pref, used for blocking out the alt_appearance.
/datum/preference/toggle/erp/belly
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_key = "erp_belly_base"

/datum/preference/toggle/erp/belly/is_accessible(datum/preferences/preferences)
	return ..() && preferences.tums_enabled() // APHELION EDIT CHANGE - Respect both master switches

/datum/preference/toggle/erp/belly/deserialize(input, datum/preferences/preferences)
	return !!input // APHELION EDIT CHANGE - Keep saved viewer choices while either switch is off.

/// Sound pref (full but not stuffed sounds)
/datum/preference/toggle/erp/belly/sound_groans
	savefile_key = "erp_belly_sound_groans"

/// Sound pref (stuffed sounds)
/datum/preference/toggle/erp/belly/sound_gurgles
	savefile_key = "erp_belly_sound_gurgles"

/// Movement sound pref (full but not stuffed sounds, plays when walking or being jostled)
/datum/preference/toggle/erp/belly/sound_move_creaks
	savefile_key = "erp_belly_sound_move_creaks"

/// Movement sound pref (stuffed sounds, plays when walking or being jostled)
/datum/preference/toggle/erp/belly/sound_move_sloshes
	savefile_key = "erp_belly_sound_move_sloshes"

/datum/preference/toggle/erp_vore_button
	category = PREFERENCE_CATEGORY_ERP
	savefile_identifier = PREFERENCE_CHARACTER
	savefile_key = "erp_belly_button"
	should_update_preview = FALSE

/datum/preference/toggle/erp_vore_button/create_default_value()
	return FALSE

/datum/preference/toggle/erp_vore_button/is_accessible(datum/preferences/preferences)
	return ..() && preferences.tums_enabled() // APHELION EDIT CHANGE - Respect both master switches

/datum/preference/toggle/erp_vore_button/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	return FALSE

/// Per-character preference for being vored.
/// Why is this not integrated into the existing vore prefs, you ask?
/// Because they aren't granular enough...and because it shows on examine, which some people might not want public.
/datum/preference/choiced/erp_vore_prey_pref
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_identifier = PREFERENCE_CHARACTER
	savefile_key = "erp_belly_vore_prey"
	should_update_preview = FALSE

/datum/preference/choiced/erp_vore_prey_pref/init_possible_values()
	return list(
		"Never",
		"Query",
		"Always",
	)

/datum/preference/choiced/erp_vore_prey_pref/create_default_value()
	return "Never"

// APHELION EDIT REMOVAL - Use normal choice validation even when the editor is disabled.
/datum/preference/choiced/erp_vore_prey_pref/is_accessible(datum/preferences/preferences)
	return ..() && preferences.tums_enabled() // APHELION EDIT CHANGE - Respect both master switches

/datum/preference/choiced/erp_vore_prey_pref/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	return FALSE

/// Game pref for how large a belly sprite you're willing to see.
/// If new sizes are added, adjust the maximum here accordingly.
/// Ignored if /toggle/erp/belly is off.
/datum/preference/numeric/erp_belly_maxsize
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_identifier = PREFERENCE_PLAYER
	savefile_key = "erp_belly_maxsize"
	step = 1
	minimum = 0
	maximum = 16

/datum/preference/numeric/erp_belly_maxsize/create_default_value()
	return 3

/datum/preference/numeric/erp_belly_maxsize/is_accessible(datum/preferences/preferences)
	return ..() && preferences.tums_enabled() && preferences.read_preference(/datum/preference/toggle/erp/belly) // APHELION EDIT CHANGE - Respect both master switches

/// Per-character pref, main sprite color.
/// This should be migrated to tricolor down the line, if spriters are interested in making alternate patterns of belly.
/datum/preference/color/erp_bellyquirk_color
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_identifier = PREFERENCE_CHARACTER
	savefile_key = "erp_bellyquirk_color"

/datum/preference/color/erp_bellyquirk_color/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	return FALSE

/// Per-character pref, determines if the belly uses the skintone spritesheet or not.
/datum/preference/toggle/erp_bellyquirk_skintone
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_identifier = PREFERENCE_CHARACTER
	savefile_key = "erp_bellyquirk_skintone"
	default_value = FALSE

/datum/preference/toggle/erp_bellyquirk_skintone/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	return FALSE

/// Per-character pref, determines if the belly is hidden when an undersuit is equipped.
/datum/preference/toggle/erp_bellyquirk_hide_with_uniform
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_identifier = PREFERENCE_CHARACTER
	savefile_key = "erp_bellyquirk_hide_with_uniform"
	default_value = FALSE

/datum/preference/toggle/erp_bellyquirk_hide_with_uniform/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	return FALSE

/// Per-character pref, determines if the belly will try and recolor to match the equipped undersuit.
/datum/preference/toggle/erp_bellyquirk_color_with_uniform
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_identifier = PREFERENCE_CHARACTER
	savefile_key = "erp_bellyquirk_color_with_uniform"
	default_value = FALSE

/datum/preference/toggle/erp_bellyquirk_color_with_uniform/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	return FALSE

/// Per-character pref, an overall sprite size modifier.
/datum/preference/numeric/erp_bellyquirk_sizemod
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_identifier = PREFERENCE_CHARACTER
	savefile_key = "erp_bellyquirk_sizemod"
	step = 0.01
	minimum = 0
	maximum = 10

/datum/preference/numeric/erp_bellyquirk_sizemod/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	return FALSE

/datum/preference/numeric/erp_bellyquirk_sizemod/create_default_value()
	return 1

/// Per-character pref, a multiplier that applies to auto-calculated stuffed size.
/datum/preference/numeric/erp_bellyquirk_sizemod_nutrition
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_identifier = PREFERENCE_CHARACTER
	savefile_key = "erp_bellyquirk_sizemod_nutrition"
	step = 0.01
	minimum = 0
	maximum = 10
	should_update_preview = FALSE

/datum/preference/numeric/erp_bellyquirk_sizemod_nutrition/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	return FALSE

/datum/preference/numeric/erp_bellyquirk_sizemod_nutrition/create_default_value()
	return 1

/// Per-character pref, a size modifier that applies specifically to calculations for sound.
/datum/preference/numeric/erp_bellyquirk_sizemod_audio
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_identifier = PREFERENCE_CHARACTER
	savefile_key = "erp_bellyquirk_sizemod_audio"
	step = 0.01
	minimum = 0
	maximum = 10
	should_update_preview = FALSE

/datum/preference/numeric/erp_bellyquirk_sizemod_audio/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	return FALSE

/datum/preference/numeric/erp_bellyquirk_sizemod_audio/create_default_value()
	return 1

/// Per-character pref, a base cosmetic size that has no noises & is unmodified by stats.  All sizes stack.
/datum/preference/numeric/erp_bellyquirk_size_base
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_identifier = PREFERENCE_CHARACTER
	savefile_key = "erp_bellyquirk_size_base"
	step = 1
	minimum = 0
	maximum = 10000

/datum/preference/numeric/erp_bellyquirk_size_base/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	return FALSE

/datum/preference/numeric/erp_bellyquirk_size_base/create_default_value()
	return 0

/// Per-character pref, a base cosmetic size that provides sounds of fullness.  All sizes stack.
/// Implied endosoma, but doesn't require actually having someone in your belly.
/datum/preference/numeric/erp_bellyquirk_size_full
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_identifier = PREFERENCE_CHARACTER
	savefile_key = "erp_bellyquirk_size_full"
	step = 1
	minimum = 0
	maximum = 10000
	should_update_preview = TRUE // APHELION EDIT CHANGE - Full size contributes to the preview sprite

/datum/preference/numeric/erp_bellyquirk_size_full/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	return FALSE

/datum/preference/numeric/erp_bellyquirk_size_full/create_default_value()
	return 0

/// Per-character pref, a base cosmetic size that provides sounds of fullness & churns.  All sizes stack.
/// Implied stuffing, but doesn't depend on your get_fullness value whatsoever.
/datum/preference/numeric/erp_bellyquirk_size_stuffed
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_identifier = PREFERENCE_CHARACTER
	savefile_key = "erp_bellyquirk_size_stuffed"
	step = 1
	minimum = 0
	maximum = 10000

/datum/preference/numeric/erp_bellyquirk_size_stuffed/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	return FALSE

/datum/preference/numeric/erp_bellyquirk_size_stuffed/create_default_value()
	return 0

/// Per-character pref, a toggle for whether this belly can make full groans.
/datum/preference/toggle/erp_bellyquirk_groans
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_identifier = PREFERENCE_CHARACTER
	savefile_key = "erp_bellyquirk_sound_groans"
	should_update_preview = FALSE

/datum/preference/toggle/erp_bellyquirk_groans/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	return FALSE

/// Per-character pref, a toggle for whether this belly can make stuffed gurgles & churns.
/datum/preference/toggle/erp_bellyquirk_gurgles
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_identifier = PREFERENCE_CHARACTER
	savefile_key = "erp_bellyquirk_sound_gurgles"
	should_update_preview = FALSE

/datum/preference/toggle/erp_bellyquirk_gurgles/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	return FALSE

/// Per-character pref, a toggle for whether this belly can make full creaks & groans during movement.
/datum/preference/toggle/erp_bellyquirk_move_creaks
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_identifier = PREFERENCE_CHARACTER
	savefile_key = "erp_bellyquirk_sound_move_creaks"
	should_update_preview = FALSE

/datum/preference/toggle/erp_bellyquirk_move_creaks/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	return FALSE

/// Per-character pref, a toggle for whether this belly can make stuffed sloshes & churns during movement.
/datum/preference/toggle/erp_bellyquirk_move_sloshes
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_identifier = PREFERENCE_CHARACTER
	savefile_key = "erp_bellyquirk_sound_move_sloshes"
	should_update_preview = FALSE

/datum/preference/toggle/erp_bellyquirk_move_sloshes/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	return FALSE

/// Per-character pref, analgous to the prey pref above.
/// Determines whether this character can act as a pred at all.
/datum/preference/choiced/erp_bellyquirk_pred_pref
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_identifier = PREFERENCE_CHARACTER
	savefile_key = "erp_bellyquirk_pred"
	should_update_preview = FALSE

/datum/preference/choiced/erp_bellyquirk_pred_pref/init_possible_values()
	return list(
		"Never",
		"Query",
		"Always",
	)

/datum/preference/choiced/erp_bellyquirk_pred_pref/create_default_value()
	return "Never"

// APHELION EDIT REMOVAL - Use normal choice validation even when the editor is disabled.
/datum/preference/choiced/erp_bellyquirk_pred_pref/is_accessible(datum/preferences/preferences)
	return ..() && preferences.tums_enabled() // APHELION EDIT CHANGE - Respect both master switches

/datum/preference/choiced/erp_bellyquirk_pred_pref/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	return FALSE

/// Per-character pref, allows for some minute layer adjustments.
/datum/preference/choiced/erp_bellyquirk_layer_mode
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_identifier = PREFERENCE_CHARACTER
	savefile_key = "erp_bellyquirk_layer_mode"

/datum/preference/choiced/erp_bellyquirk_layer_mode/init_possible_values()
	// Calculate sanitized options once from the belly_function list.
	var/static/list/layer_options = null
	if(layer_options == null)
		layer_options = list()
		for(var/text in /obj/item/belly_function::layer_options)
			layer_options += text
	return layer_options

/datum/preference/choiced/erp_bellyquirk_layer_mode/create_default_value()
	return "Standard"

// APHELION EDIT REMOVAL - Use normal choice validation even when the editor is disabled.
/datum/preference/choiced/erp_bellyquirk_layer_mode/is_accessible(datum/preferences/preferences)
	return ..() && preferences.tums_enabled() // APHELION EDIT CHANGE - Respect both master switches

/datum/preference/choiced/erp_bellyquirk_layer_mode/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	return FALSE

/// Per-character pref, a default size for a newly-nommed guest.
/datum/preference/numeric/erp_bellyquirk_size_endo
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_identifier = PREFERENCE_CHARACTER
	savefile_key = "erp_bellyquirk_size_endo"
	step = 1
	minimum = 0
	maximum = 10000
	should_update_preview = FALSE

/datum/preference/numeric/erp_bellyquirk_size_endo/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	return FALSE

/datum/preference/numeric/erp_bellyquirk_size_endo/create_default_value()
	return 1000

/// Per-character pref, how big this belly can actually get.
/// If this is below someone's game prefs, they won't see it go above that.
/// If someone's game prefs are below this, they won't see it go above their prefs, even if this gets bigger.
/datum/preference/numeric/erp_bellyquirk_maxsize
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_identifier = PREFERENCE_CHARACTER
	savefile_key = "erp_bellyquirk_maxsize"
	step = 1
	minimum = 0
	maximum = 16

/datum/preference/numeric/erp_bellyquirk_maxsize/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	return FALSE

/datum/preference/numeric/erp_bellyquirk_maxsize/create_default_value()
	return 16
