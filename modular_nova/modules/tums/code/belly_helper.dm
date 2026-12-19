// APHELION EDIT CHANGE START - Share the original rounding-sensitive curve with preferences.
/// Radius used by sprites and sounds after applying the relevant size multiplier.
/proc/tums_volume(scaled_size)
	if(scaled_size <= 0)
		return 0
	return ((scaled_size ** 1.5) / (4/3) / PI) ** (1/3)
// APHELION EDIT CHANGE END

/obj/item/belly_function
	name = "bwelly"
	desc = "You shouldn't see this, yell at an admin!!"

	icon_state = "bwelly"
	base_icon_state = "belly"
	icon = 'modular_nova/modules/tums/icons/helpers.dmi'
	worn_icon = 'modular_nova/modules/tums/icons/bellies.dmi'
	worn_icon_teshari ='modular_nova/modules/tums/icons/bellies_teshari.dmi'
	/// Worn icon used for XL sizes that require a 64x64 sprite.
	var/icon/worn_icon_64x ='modular_nova/modules/tums/icons/bellies_64x.dmi'
	/// Worn icon used for XL sizes on a teshari that require a 64x64 sprite.
	var/icon/worn_icon_teshari_64x ='modular_nova/modules/tums/icons/bellies_teshari_64x.dmi'

	w_class = WEIGHT_CLASS_TINY
	color = "#ffffff"
	var/draw_color = "#ffffff"

	/// Whether or not to use the skintone spritesheet.
	var/use_skintone = FALSE
	/// Bespoke icons used for skintone bellies.  No teshi subvariant as of yet as it's PROBABLY unneeded.
	var/icon/skintone_worn_icon = 'modular_nova/modules/tums/icons/skintone_bellies.dmi'
	var/icon/skintone_worn_icon_64x ='modular_nova/modules/tums/icons/skintone_bellies_64x.dmi'

	actions_types = list(
		/datum/action/item_action/belly_menu/access,
	)

	var/mob/living/carbon/human/lastuser = null

	// APHELION EDIT CHANGE START - Tums guest, sound and sprite state.
	/// Each guest maps to their escape action.
	var/list/datum/action/item_action/belly_menu/escape/escape_helpers
	/// Player who accepted these guests. Cleared on the last departure.
	var/host_ckey
	/// Sum of the current guests' individual sizes.
	var/total_endo_size = 0

	/// Default size copied to each guest at entry.
	var/endo_size = 1000
	/// Overall sprite multiplier.
	var/sizemod = 1
	/// Multiplier for nutrition and stomach contents.
	var/sizemod_nutrition = 1
	/// Sound multiplier independent of sprite size. Zero silences all categories.
	var/sizemod_audio = 1
	/// Maximum sprite size before the viewer's own cap.
	var/maxsize = 16
	/// Cosmetic size affects only the sprite.
	var/base_size_cosmetic = 0
	/// Full size adds to guest size.
	var/base_size_full = 0
	/// Stuffed size adds to nutrition.
	var/base_size_stuffed = 0

	/// Sound categories enabled by this wearer. Listeners apply their own preferences separately.
	var/allow_sound_groans = TRUE
	var/allow_sound_gurgles = TRUE
	var/allow_sound_move_creaks = TRUE
	var/allow_sound_move_sloshes = TRUE
	/// Hide the sprite while clothing covers the chest.
	var/hide_with_uniform = FALSE
	/// Match the uniform's first color.
	var/color_with_uniform = FALSE
	/// Host consent for new interactions.
	var/pred_mode = "Query"

	/// Automatic cooldowns advance with time and fullness.
	var/full_cooldown = 6
	var/stuff_minor_cooldown = 3
	var/stuff_major_cooldown = 9
	/// Movement cooldowns advance with each step.
	var/move_creak_cooldown = 6
	var/move_slosh_cooldown = 6
	/// Sound intensity from guests, base fullness and stuffing.
	var/total_fullness = 0
	/// Sound intensity from stuffing alone.
	var/stuffed_temp = 0

	/// Size of the displayed sprite. Zero means no active sprite.
	var/last_size = 0
	/// Radius before rounding or clamping.
	var/current_size_unclamped = 0
	/// Front, back and side overlays. A null front indicates no active sprite.
	var/image/overlay_south
	var/image/overlay_north
	var/image/overlay_horizontal
	/// Skintone depends on both the toggle and whether the uniform changed the chosen color.
	var/rendered_skintone
	/// Species drives offsets, opacity and alternate appearance masks.
	var/rendered_species
	/// Front and side share the same layer setting.
	var/rendered_layer
	/// Cache one pixel from a named sheet. Generated icons can change in place.
	var/sampled_file
	var/sampled_state
	var/sampled_x
	var/sampled_y
	var/sampled_color
	// APHELION EDIT CHANGE END

	// APHELION EDIT CHANGE START - Bundle each sound in the compiled resources for packaged deployments.

	/// Full creaks, groans & similar (allow_sound_groans, full_cooldown)
	var/static/list/full_sounds = list(
		'modular_nova/modules/tums/sounds/creaks/creak1.ogg',
		'modular_nova/modules/tums/sounds/creaks/creak2.ogg',
		'modular_nova/modules/tums/sounds/creaks/creak3.ogg',
		'modular_nova/modules/tums/sounds/creaks/creak4.ogg',
		'modular_nova/modules/tums/sounds/creaks/creak5.ogg',
		'modular_nova/modules/tums/sounds/creaks/creak6.ogg',
		'modular_nova/modules/tums/sounds/creaks/creak7.ogg',
		'modular_nova/modules/tums/sounds/creaks/creak8.ogg',
		'modular_nova/modules/tums/sounds/creaks/creak9.ogg',
		'modular_nova/modules/tums/sounds/creaks/creak10.ogg',
	)

	/// Low-level stuffed digestion noises (allow_sound_gurgles, stuff_minor_cooldown)
	var/static/list/stuff_minor = list(
		'modular_nova/modules/tums/sounds/gurgles/gurgle1.ogg',
		'modular_nova/modules/tums/sounds/gurgles/gurgle2.ogg',
		'modular_nova/modules/tums/sounds/gurgles/gurgle3.ogg',
		'modular_nova/modules/tums/sounds/gurgles/gurgle4.ogg',
		'modular_nova/modules/tums/sounds/gurgles/gurgle5.ogg',
		'modular_nova/modules/tums/sounds/gurgles/gurgle6.ogg',
		'modular_nova/modules/tums/sounds/gurgles/gurgle7.ogg',
		'modular_nova/modules/tums/sounds/gurgles/gurgle8.ogg',
		'modular_nova/modules/tums/sounds/gurgles/gurgle9.ogg',
		'modular_nova/modules/tums/sounds/gurgles/gurgle10.ogg',
		'modular_nova/modules/tums/sounds/gurgles/gurgle11.ogg',
		'modular_nova/modules/tums/sounds/gurgles/gurgle12.ogg',
		'modular_nova/modules/tums/sounds/gurgles/gurgle13.ogg',
		'modular_nova/modules/tums/sounds/gurgles/gurgle14.ogg',
		'modular_nova/modules/tums/sounds/gurgles/gurgle15.ogg',
		'modular_nova/modules/tums/sounds/gurgles/gurgle16.ogg',
		'modular_nova/modules/tums/sounds/gurgles/gurgle17.ogg',
		'modular_nova/modules/tums/sounds/gurgles/gurgle18.ogg',
		'modular_nova/modules/tums/sounds/gurgles/gurgle19.ogg',
		'modular_nova/modules/tums/sounds/gurgles/gurgle20.ogg',
		'modular_nova/modules/tums/sounds/gurgles/gurgle21.ogg',
		'modular_nova/modules/tums/sounds/gurgles/gurgle22.ogg',
		'modular_nova/modules/tums/sounds/gurgles/gurgle23.ogg',
	)

	/// Noisier gurgles and churns for being very stuffed (allow_sound_gurgles, stuff_major_cooldown)
	var/static/list/stuff_major = list(
		'modular_nova/modules/tums/sounds/churns/churn1.ogg',
		'modular_nova/modules/tums/sounds/churns/churn2.ogg',
		'modular_nova/modules/tums/sounds/churns/churn3.ogg',
		'modular_nova/modules/tums/sounds/churns/churn4.ogg',
		'modular_nova/modules/tums/sounds/churns/churn5.ogg',
		'modular_nova/modules/tums/sounds/churns/churn6.ogg',
		'modular_nova/modules/tums/sounds/churns/churn7.ogg',
		'modular_nova/modules/tums/sounds/churns/churn8.ogg',
		'modular_nova/modules/tums/sounds/churns/churn9.ogg',
	)

	/// Movement noise for a full but not sloshy tummy (allow_sound_move_creaks, move_creak_cooldown)
	var/static/list/move_creaks = list(
		'modular_nova/modules/tums/sounds/growls/growl1.ogg',
		'modular_nova/modules/tums/sounds/growls/growl2.ogg',
		'modular_nova/modules/tums/sounds/growls/growl3.ogg',
		'modular_nova/modules/tums/sounds/growls/growl4.ogg',
		'modular_nova/modules/tums/sounds/growls/growl5.ogg',
		'modular_nova/modules/tums/sounds/growls/growl6.ogg',
	)

	/// Movement noise for an overfull, stuffed tummy (allow_sound_move_sloshes, move_slosh_cooldown)
	var/static/list/slosh_sounds = list(
		'modular_nova/modules/tums/sounds/sloshes/bigslosh1.ogg',
		'modular_nova/modules/tums/sounds/sloshes/bigslosh2.ogg',
		'modular_nova/modules/tums/sounds/sloshes/bigslosh3.ogg',
		'modular_nova/modules/tums/sounds/sloshes/bigslosh4.ogg',
		'modular_nova/modules/tums/sounds/sloshes/slosh1.ogg',
		'modular_nova/modules/tums/sounds/sloshes/slosh2.ogg',
	)

	// APHELION EDIT CHANGE END

	// APHELION EDIT CHANGE START - Only the front and sides share the selected layer.
	var/horizontal_layer = UNIFORM_LAYER
	var/south_layer = UNIFORM_LAYER
	var/north_layer = BODY_BEHIND_LAYER
	var/layer_mode = "Standard"
	var/static/list/layer_options = list("Standard" = UNIFORM_LAYER, "Above Most Genitals" = UNIFORM_LAYER - 0.05, "Beneath Undersuit" = BODY_ADJ_LAYER)
	// APHELION EDIT CHANGE END

// APHELION EDIT CHANGE START - Tums guest and wearer lifetimes.
/obj/item/belly_function/item_action_slot_check(slot, mob/user, datum/action/action)
	if(!ishuman(user))
		return FALSE
	var/mob/living/carbon/human/host = user
	var/datum/quirk/belly/quirk = host.get_quirk(/datum/quirk/belly)
	return quirk?.the_bwelly == src

/obj/item/belly_function/Destroy(force)
	if(lastuser)
		remove_from_user(lastuser)
	else
		release_guests()
	return ..()

/// The action and the breath template only live as long as this stay.
/obj/item/belly_function/Exited(atom/movable/gone, direction)
	. = ..()
	if(gone in escape_helpers)
		forget_guest(gone)

/obj/item/belly_function/proc/forget_guest(mob/living/carbon/human/guest)
	var/datum/action/item_action/belly_menu/escape/helper = escape_helpers[guest]
	UnregisterSignal(guest, COMSIG_MOB_LOGIN)
	total_endo_size -= helper.guest_size
	LAZYREMOVE(escape_helpers, guest)
	if(!length(escape_helpers))
		host_ckey = null
		total_endo_size = 0
	if(!QDELETED(helper))
		qdel(helper)

/// Exited owns cleanup, including unrelated force moves and deletion. Never pull a former guest back.
/obj/item/belly_function/proc/free_target(mob/living/carbon/human/guest)
	var/datum/action/item_action/belly_menu/escape/helper = LAZYACCESS(escape_helpers, guest)
	// During action destruction the entry remains valid until Remove finishes.
	if(!helper)
		return FALSE
	if(QDELETED(guest) || guest.loc != src)
		forget_guest(guest)
		return FALSE
	var/atom/destination = lastuser?.drop_location() || drop_location() || helper.entry_turf
	return destination && guest.forceMove(destination)

/// Release before moving the helper off the wearer, while their drop location is still available.
/obj/item/belly_function/proc/release_guests()
	for(var/mob/living/carbon/human/guest as anything in escape_helpers)
		free_target(guest)

/// Don't accumulate pending movement sounds for a muted category.
/obj/item/belly_function/proc/on_step()
	SIGNAL_HANDLER
	if(allow_sound_move_creaks && total_fullness >= 3)
		move_creak_cooldown -= 0.05 * total_fullness
	if(allow_sound_move_sloshes && stuffed_temp >= 2)
		move_slosh_cooldown -= 0.05 * (stuffed_temp + (total_fullness / 10))

/// Both the host and guest can make these sounds deliberately.
/obj/item/belly_function/proc/play_jostle_sounds()
	if(!sizemod_audio)
		return
	if(allow_sound_move_creaks)
		play_creak()
	if(stuffed_temp > 1 && allow_sound_move_sloshes)
		play_slosh()

/obj/item/belly_function/proc/play_creak()
	playsound_if_pref(lastuser || src, pick(move_creaks), min(10 + round(total_fullness / 40, 1), 30), TRUE, frequency = rand(40000, 50000), pref_to_check = /datum/preference/toggle/erp/belly/sound_move_creaks)

/obj/item/belly_function/proc/play_slosh()
	playsound_if_pref(lastuser || src, pick(slosh_sounds), min(20 + round(total_fullness / 32, 1), 50), TRUE, frequency = rand(40000, 50000), pref_to_check = /datum/preference/toggle/erp/belly/sound_move_sloshes)

/// A dialog can outlive a body swap or a disabled quirk.
/obj/item/belly_function/proc/owns_config_menu(mob/living/user, client/host_client)
	return !QDELETED(src) && !QDELETED(user) && loc == user && lastuser == user \
		&& host_client && host_client == user.client && host_client.prefs?.belly_quirk_enabled()

/// Reentry creates a new action. Older prompts and buttons no longer apply.
/obj/item/belly_function/proc/owns_guest_action(datum/action/item_action/belly_menu/escape/helper)
	if(QDELETED(helper) || QDELETED(helper.owner))
		return FALSE
	return helper.owner.loc == src && LAZYACCESS(escape_helpers, helper.owner) == helper

/// Disambiguate guests with the same name and keep each selection tied to its action.
/obj/item/belly_function/proc/config_menu(mob/living/user)
	var/client/host_client = user.client
	var/list/sizes = list()
	var/list/releases = list()
	var/list/used_names = list()
	for(var/mob/living/carbon/human/guest, helper in escape_helpers)
		var/label = avoid_assoc_duplicate_keys(guest.name, used_names)
		sizes["Set Size of [label]"] = helper
		releases["Release [label]"] = helper

	var/choice = tgui_input_list(user, "Select an action", "Belly Control", list("Edit Settings") + sizes + releases)
	if(!choice || !owns_config_menu(user, host_client))
		return
	if(choice == "Edit Settings")
		GLOB.erp_belly_prefshelper.ui_interact(user)
		return
	var/datum/action/item_action/belly_menu/escape/helper = releases[choice] || sizes[choice]
	if(!owns_guest_action(helper))
		return
	var/mob/living/carbon/human/guest = helper.owner
	if(choice in releases)
		free_target(guest)
		return
	var/new_size = tgui_input_number(user, "What size should [guest.name] be? (0-10000, 1000 is typical)", "Endo Size", helper.guest_size, max_value = 10000, min_value = 0)
	if(!IS_FINITE(new_size) || !ISINRANGE(new_size, 0, 10000))
		return
	if(!owns_config_menu(user, host_client) || !owns_guest_action(helper))
		return
	total_endo_size += new_size - helper.guest_size
	helper.guest_size = new_size

/// Actions and signals apply even at sprite size zero.
/obj/item/belly_function/proc/apply_to_user(mob/living/carbon/human/user)
	if(lastuser && lastuser != user)
		remove_from_user(lastuser)
	if(!istype(user) || QDELETED(user) || lastuser == user)
		return
	lastuser = user
	for(var/datum/action/action as anything in actions)
		give_item_action(action, user, null)
	RegisterSignal(user, COMSIG_GENERAL_STEP_ACTION, PROC_REF(on_step))
	RegisterSignal(user, COMSIG_MOB_LOGIN, PROC_REF(on_host_login))
	RegisterSignal(user, COMSIG_QDELETING, PROC_REF(on_user_deleted))

/// Reconnecting to an existing stay does not opt a replacement player in.
/obj/item/belly_function/proc/on_host_login(mob/living/carbon/human/host)
	SIGNAL_HANDLER
	if(!length(escape_helpers))
		return
	var/datum/client_interface/player = GET_CLIENT(host)
	if(player?.ckey != host_ckey || !player?.prefs?.belly_quirk_enabled() || pred_mode == "Never")
		release_guests()

/obj/item/belly_function/proc/on_guest_login(mob/living/carbon/human/guest)
	SIGNAL_HANDLER
	var/datum/client_interface/player = GET_CLIENT(guest)
	var/datum/action/item_action/belly_menu/escape/helper = LAZYACCESS(escape_helpers, guest)
	if(player?.ckey != helper?.guest_ckey || !player?.prefs?.tums_prey_mode())
		free_target(guest)

/obj/item/belly_function/proc/on_user_deleted()
	SIGNAL_HANDLER
	qdel(src)

/obj/item/belly_function/proc/remove_from_user(mob/user)
	if(!user || user != lastuser)
		return
	release_guests()
	for(var/datum/action/action_item_has as anything in actions)
		if(action_item_has.owner == user)
			action_item_has.Remove(user)
	clear_belly_overlays(user)
	UnregisterSignal(user, list(COMSIG_GENERAL_STEP_ACTION, COMSIG_MOB_LOGIN, COMSIG_QDELETING))
	lastuser = null

/obj/item/belly_function/proc/update_layer_mode(new_layer_mode, notify = TRUE)
	if(!(new_layer_mode in layer_options))
		return
	layer_mode = new_layer_mode
	horizontal_layer = layer_options[layer_mode]
	south_layer = horizontal_layer
	if(notify && lastuser)
		to_chat(lastuser, span_notice("Setting belly layer mode to [layer_mode], with calculated layer [horizontal_layer]"))

/// The first greyscale channel or the first configured sample pixel of a non-greyscale uniform.
/obj/item/belly_function/proc/uniform_color(obj/item/clothing/under/uniform)
	if(uniform.greyscale_colors)
		var/colors = uniform.greyscale_colors
		return copytext(colors, 1, findtext(colors, "#", 2))

	var/list/coord = LAZYACCESS(uniform.species_clothing_color_coords, 1)
	if(length(coord) < 2)
		return
	var/file = uniform.worn_icon || uniform.icon
	var/state = uniform.worn_icon_state || uniform.icon_state
	if(!file)
		return
	if(sampled_file == file && sampled_state == state && sampled_x == coord[1] && sampled_y == coord[2])
		return sampled_color
	var/icon/sprite = icon(file, state, SOUTH, 1)
	var/pixel = sprite?.GetPixel(coord[1], coord[2])
	if(isfile(file) && length("[file]"))
		sampled_file = file
		sampled_state = state
		sampled_x = coord[1]
		sampled_y = coord[2]
		sampled_color = pixel
	return pixel

/// Compute only the inputs that affect the visible sprite. The item itself has no dynamic icon state.
/obj/item/belly_function/proc/update_belly_sprite(mob/living/carbon/human/user, size)
	if(size && hide_with_uniform && !user.is_topless())
		size = 0
	if(!size)
		if(last_size)
			refresh_overlays(user, 0)
		return

	var/new_color = color
	if(color_with_uniform && user.w_uniform)
		new_color = uniform_color(user.w_uniform) || color
	var/skintone = use_skintone && new_color == color
	var/species = user.dna.species.type
	if(size == last_size && draw_color == new_color && rendered_skintone == skintone && rendered_layer == horizontal_layer && rendered_species == species)
		return

	draw_color = new_color
	rendered_skintone = skintone
	rendered_layer = horizontal_layer
	rendered_species = species
	refresh_overlays(user, size)
// APHELION EDIT CHANGE END

/// Refresh the sprite and advance sound cooldowns using the current fullness.
/obj/item/belly_function/proc/belly_process(seconds_per_tick)
	// APHELION EDIT CHANGE START - Only sample nutrition and appearance inputs when needed.
	var/mob/living/carbon/human/user = loc
	if(!istype(user) || QDELETED(user) || !user.dna?.species)
		return

	var/stuffed = base_size_stuffed
	if(sizemod_nutrition)
		stuffed += max(0, (user.get_fullness() - (user.nutrition * 0.6) - 500) * sizemod_nutrition)
	var/fullness = base_size_full + total_endo_size + stuffed
	current_size_unclamped = tums_volume((fullness + base_size_cosmetic) / 10 * sizemod)
	update_belly_sprite(user, clamp(round(current_size_unclamped, 1), 0, min(maxsize, 16)))

	// Preserve the linear contribution at positive multipliers. Zero silences both contributions.
	if(!fullness || !sizemod_audio)
		total_fullness = 0
		stuffed_temp = 0
	else
		total_fullness = (tums_volume(fullness / 10 * sizemod_audio) / 3) + (fullness / 1000)
		stuffed_temp = stuffed == fullness ? total_fullness : (tums_volume(stuffed / 10 * sizemod_audio) / 3) + (stuffed / 1000)
	// APHELION EDIT CHANGE END

	// Automatic sounds use separate cooldowns for each category.
	if(allow_sound_groans && total_fullness >= 1)
		full_cooldown -= seconds_per_tick * total_fullness
		if(full_cooldown < 0)
			full_cooldown = rand(6, 36)
			playsound_if_pref(user, pick(full_sounds), min(10 + round(total_fullness / 40, 1), 30), TRUE, frequency = rand(40000, 50000), pref_to_check = /datum/preference/toggle/erp/belly/sound_groans)
	if(allow_sound_gurgles && stuffed_temp >= 1)
		stuff_minor_cooldown -= seconds_per_tick * (stuffed_temp + total_fullness / 5)
		if(stuff_minor_cooldown < 0)
			stuff_minor_cooldown = rand(3, 6)
			playsound_if_pref(user, pick(stuff_minor), min(12 + round(total_fullness / 40, 1), 30), TRUE, frequency = rand(40000, 50000), pref_to_check = /datum/preference/toggle/erp/belly/sound_gurgles)
	if(allow_sound_gurgles && stuffed_temp >= 3)
		stuff_major_cooldown -= seconds_per_tick * (stuffed_temp + total_fullness / 10)
		if(stuff_major_cooldown < 0)
			stuff_major_cooldown = rand(9, 60)
			playsound_if_pref(user, pick(stuff_major), min(20 + round(total_fullness / 32, 1), 50), TRUE, frequency = rand(40000, 50000), pref_to_check = /datum/preference/toggle/erp/belly/sound_gurgles)
	// APHELION EDIT CHANGE START - Discard a pending step if this sound no longer applies.
	if(move_creak_cooldown < 0)
		if(allow_sound_move_creaks && total_fullness >= 3)
			move_creak_cooldown = rand(15, 60)
			play_creak()
		else
			move_creak_cooldown = initial(move_creak_cooldown)
	if(move_slosh_cooldown < 0)
		if(allow_sound_move_sloshes && stuffed_temp >= 2)
			move_slosh_cooldown = rand(15, 60)
			play_slosh()
		else
			move_slosh_cooldown = initial(move_slosh_cooldown)
	// APHELION EDIT CHANGE END

// APHELION EDIT CHANGE START - Keep the source mixture independent of each consumed breath.
/obj/item/belly_function/handle_internal_lifeform(mob/lifeform_inside_me, breath_request)
	var/datum/action/item_action/belly_menu/escape/helper = LAZYACCESS(escape_helpers, lifeform_inside_me)
	if(!helper)
		return ..()
	if(breath_request > 0)
		return helper.breath_template.copy()
// APHELION EDIT CHANGE END
