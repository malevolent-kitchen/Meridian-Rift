/area
	luminosity = 1
	///List of mutable appearances we underlay to show light
	///In the form plane offset + 1 -> appearance to use
	var/list/mutable_appearance/lighting_effects = null
	///Whether this area has a currently active base lighting, bool
	var/area_has_base_lighting = FALSE
	///alpha 0-255 of lighting_effect and thus baselighting intensity
	var/base_lighting_alpha = 0
	///The colour of the light acting on this area
	var/base_lighting_color = COLOR_WHITE

/area/proc/set_base_lighting(new_base_lighting_color = -1, new_alpha = -1)
	if(base_lighting_alpha == new_alpha && base_lighting_color == new_base_lighting_color)
		return FALSE
	if(new_alpha != -1)
		base_lighting_alpha = new_alpha
	if(new_base_lighting_color != -1)
		base_lighting_color = new_base_lighting_color
	update_base_lighting()
	return TRUE

/area/vv_edit_var(var_name, var_value)
	switch(var_name)
		if(NAMEOF(src, base_lighting_color))
			set_base_lighting(new_base_lighting_color = var_value)
			return TRUE
		if(NAMEOF(src, base_lighting_alpha))
			set_base_lighting(new_alpha = var_value)
			return TRUE
		if(NAMEOF(src, static_lighting))
			if(!static_lighting)
				create_area_lighting_objects()
			else
				remove_area_lighting_objects()

	return ..()

/area/proc/update_base_lighting()
	if(!area_has_base_lighting && (!base_lighting_alpha || !base_lighting_color))
		return

	if(!area_has_base_lighting)
		add_base_lighting()
		return
	remove_base_lighting()
	if(base_lighting_alpha && base_lighting_color)
		add_base_lighting()

/area/proc/remove_base_lighting()
	UnregisterSignal(SSdcs, COMSIG_STARLIGHT_COLOR_CHANGED)
	var/list/z_offsets = SSmapping.z_level_to_plane_offset
	if(length(lighting_effects) > 1)
		for(var/area_zlevel in 1 to get_highest_zlevel())
			if(z_offsets[area_zlevel])
				for(var/turf/T as anything in get_turfs_by_zlevel(area_zlevel))
					T.cut_overlay(lighting_effects[z_offsets[T.z] + 1])
	cut_overlay(lighting_effects[1])
	lighting_effects = null
	area_has_base_lighting = FALSE

// APHELION EDIT ADDITION START - CONDO_APARTMENTS - See modular_nova/modules/condo_apartments
/// One plane offset's worth of base lighting appearance. Split out of add_base_lighting() so
/// grow_base_lighting_effects() below can build the same thing for offsets that only start existing later.
/area/proc/build_base_lighting_effect(offset)
	var/mutable_appearance/light
	if(base_lighting_color == COLOR_STARLIGHT)
		light = new(GLOB.starlight_overlays[offset + 1])
	else
		light = mutable_appearance('icons/effects/alphacolors.dmi', "white")
		light.color = base_lighting_color
	light.layer = LIGHTING_PRIMARY_LAYER
	light.blend_mode = BLEND_ADD
	light.appearance_flags = RESET_TRANSFORM | RESET_ALPHA | RESET_COLOR
	light.alpha = base_lighting_alpha
	SET_PLANE_W_SCALAR(light, LIGHTING_PLANE, offset)
	return light

/// lighting_effects is indexed by z_level_to_plane_offset[z] + 1, but it's only ever sized once - at the moment the
/// area first gained base lighting. A z-stack created after that (SSdistricts builds a four-storey one at
/// INITSTAGE_LAST) pushes max_plane_offset past that size, and every read of it - transfer_area_lighting(),
/// ChangeTurf() - then indexes off the end. Called from SSmapping.generate_offset_lists().
/area/proc/grow_base_lighting_effects(old_max, new_max)
	if(!area_has_base_lighting || !length(lighting_effects))
		return
	for(var/offset in old_max + 1 to new_max)
		lighting_effects += build_base_lighting_effect(offset)
// APHELION EDIT ADDITION END

/area/proc/add_base_lighting()
	lighting_effects = list()
	for(var/offset in 0 to SSmapping.max_plane_offset)
		// APHELION EDIT CHANGE - CONDO_APARTMENTS - ORIGINAL: the appearance was built inline here
		lighting_effects += build_base_lighting_effect(offset)

	if(base_lighting_color == COLOR_STARLIGHT)
		// Ok this is gonna be dumb
		// We rely on render_source working, and it DOES NOT APPEAR TO in area rendering
		// So we're gonna have to update the area's overlay manually. everything else can be automatic tho
		// Fortunately the first overlay is only ever used by the area, soooo
		var/mutable_appearance/light = mutable_appearance('icons/effects/alphacolors.dmi', "white")
		light.layer = LIGHTING_PRIMARY_LAYER
		light.blend_mode = BLEND_ADD
		light.appearance_flags = RESET_TRANSFORM | RESET_ALPHA | RESET_COLOR
		light.color = GLOB.starlight_color
		light.alpha = base_lighting_alpha
		SET_PLANE_W_SCALAR(light, LIGHTING_PLANE, 0)
		lighting_effects[1] = light
		RegisterSignal(SSdcs, COMSIG_STARLIGHT_COLOR_CHANGED, PROC_REF(starlight_changed))

	add_overlay(lighting_effects[1])
	var/list/z_offsets = SSmapping.z_level_to_plane_offset
	for (var/area_zlevel in 1 to get_highest_zlevel())
		// We will only add overlays to turfs not on the first z layer, because that's a significantly lesser portion
		// And we need to do them separate, or lighting will go fuckey
		// This inside loop is EXTREMELY hot because it's run by space tiles, so we do the if check once on the outside
		if(length(lighting_effects) > 1 && z_offsets[area_zlevel])
			var/lighting_effect_to_add = lighting_effects[z_offsets[area_zlevel] + 1]
			for(var/turf/area_turf as anything in get_turfs_by_zlevel(area_zlevel))
				area_turf.luminosity = 1
				area_turf.add_overlay(lighting_effect_to_add)
		else
			for(var/turf/area_turf as anything in get_turfs_by_zlevel(area_zlevel))
				area_turf.luminosity = 1

	area_has_base_lighting = TRUE

/area/proc/starlight_changed(datum/source, old_star, new_star)
	var/mutable_appearance/old_star_effect = mutable_appearance('icons/effects/alphacolors.dmi', "white")
	old_star_effect.layer = LIGHTING_PRIMARY_LAYER
	old_star_effect.blend_mode = BLEND_ADD
	old_star_effect.appearance_flags = RESET_TRANSFORM | RESET_ALPHA | RESET_COLOR
	old_star_effect.color = old_star
	old_star_effect.alpha = base_lighting_alpha
	SET_PLANE_W_SCALAR(old_star_effect, LIGHTING_PLANE, 0)
	cut_overlay(old_star_effect)
	var/mutable_appearance/new_star_effect = mutable_appearance('icons/effects/alphacolors.dmi', "white")
	new_star_effect.layer = LIGHTING_PRIMARY_LAYER
	new_star_effect.blend_mode = BLEND_ADD
	new_star_effect.appearance_flags = RESET_TRANSFORM | RESET_ALPHA | RESET_COLOR
	new_star_effect.color = new_star
	new_star_effect.alpha = base_lighting_alpha
	SET_PLANE_W_SCALAR(new_star_effect, LIGHTING_PLANE, 0)
	add_overlay(new_star_effect)
	lighting_effects[1] = new_star_effect
