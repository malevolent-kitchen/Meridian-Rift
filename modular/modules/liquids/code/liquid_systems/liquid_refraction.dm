/// The floor samples one map per plane offset. The unlit game plate draws walls and mobs separately.
/atom/movable/screen/plane_master/water_refraction
	name = "Water refraction"
	documentation = "Animated displacement of the floor under deep water. The map itself is invisible."
	plane = WATER_REFRACTION_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	appearance_flags = PLANE_MASTER | NO_CLIENT_COLOR
	render_target = WATER_REFRACTION_RENDER_TARGET
	render_relay_planes = list()

/datum/preference/toggle/water_refraction
	category = PREFERENCE_CATEGORY_GAME_PREFERENCES
	savefile_key = "water_refraction"
	savefile_identifier = PREFERENCE_PLAYER
	default_value = FALSE

/datum/preference/toggle/water_refraction/apply_to_client_updated(client/client, value)
	var/datum/hud/hud = client.mob?.hud_used
	if(!hud)
		return
	for(var/group_key in hud.master_groups)
		for(var/atom/movable/screen/plane_master/floor/floor_plane as anything in hud.get_true_plane_masters(FLOOR_PLANE, group_key))
			floor_plane?.set_water_refraction(value)

/atom/movable/screen/plane_master/floor/show_to(mob/viewer)
	. = ..()
	if(.)
		set_water_refraction(viewer?.canon_client?.prefs?.read_preference(/datum/preference/toggle/water_refraction))

/atom/movable/screen/plane_master/floor/hide_from(mob/viewer)
	set_water_refraction(FALSE)
	return ..()

/// Only floors with refraction enabled need a signal for the first and last slice at their offset.
/atom/movable/screen/plane_master/floor/proc/set_water_refraction(enabled)
	if(enabled)
		RegisterSignal(GLOB, COMSIG_WATER_REFRACTION(offset), PROC_REF(update_water_filter), override = TRUE)
	else
		UnregisterSignal(GLOB, COMSIG_WATER_REFRACTION(offset))
	update_water_filter(GLOB, enabled && SSliquids.refracting_tiles[offset])

/atom/movable/screen/plane_master/floor/proc/update_water_filter(datum/source, active)
	SIGNAL_HANDLER

	if(active)
		if(!get_filter("water_refraction"))
			// At size 127, map values 127, 128 and 129 sample whole pixels.
			add_filter("water_refraction", 1, displacement_map_filter(render_source = OFFSET_RENDER_TARGET(WATER_REFRACTION_RENDER_TARGET, offset), size = 127))
	else if(get_filter("water_refraction"))
		remove_filter("water_refraction")

/// Count visible slices to remove the filter from each dry plane, even after a shuttle move or a turf
/// change.
/obj/effect/abstract/liquid_turf/proc/set_refraction_offset(new_offset)
	if(isnull(refraction_offset) == isnull(new_offset) && refraction_offset == new_offset)
		return
	if(!isnull(refraction_offset))
		SSliquids.refracting_tiles[refraction_offset] -= 1
		if(!SSliquids.refracting_tiles[refraction_offset])
			SEND_SIGNAL(GLOB, COMSIG_WATER_REFRACTION(refraction_offset), FALSE)
	refraction_offset = new_offset
	if(!isnull(new_offset))
		SSliquids.refracting_tiles[new_offset] += 1
		if(SSliquids.refracting_tiles[new_offset] == 1)
			SEND_SIGNAL(GLOB, COMSIG_WATER_REFRACTION(new_offset), TRUE)
