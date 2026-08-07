// CONDO_APARTMENTS/DISTRICTS: tracks which custom layer type (if any) is showing - without it, leaving a
// custom-parallax z-level for one with the same numeric settings as before would make set_layer_settings() see
// nothing worth regenerating and leave the custom layer stuck on screen.
/atom/movable/screen/parallax_home/var/currently_showing_custom_layer_type

/// Displays a caller-supplied layer list directly, bypassing regenerate_layers()'s hardcoded switch (which has no
/// hook for a custom layer type).
/atom/movable/screen/parallax_home/proc/display_custom_layers(list/atom/movable/screen/parallax_layer/custom_layers)
	clear_layers()
	parallax_layers_cached = custom_layers
	currently_showing_custom_layer_type = length(custom_layers) ? custom_layers[1].type : null
	display_layers()

// CONDO_APARTMENTS/DISTRICTS: tack-on override - forces a real regenerate_layers() when a custom layer is
// currently showing, since the base short-circuit can't see past one; otherwise unchanged.
/atom/movable/screen/parallax_home/set_layer_settings(layers_to_draw, draw_old_space, animate_parallax)
	if(!currently_showing_custom_layer_type)
		return ..()
	currently_showing_custom_layer_type = null
	src.animate_parallax = animate_parallax
	src.layers_to_draw = layers_to_draw
	src.draw_old_space = draw_old_space
	regenerate_layers()

// CONDO_APARTMENTS/DISTRICTS: tack-on override - ZTRAIT_DISTRICT_SKY holds the resolved parallax layer type for
// whichever district this z-level belongs to; falls through to the base behavior everywhere else.
/datum/hud/apply_parallax_pref()
	var/turf/screen_location = get_turf(mymob)
	var/atom/movable/screen/parallax_layer/district_sky/parallax_layer_type = SSmapping.level_trait(screen_location?.z, ZTRAIT_DISTRICT_SKY)
	if(!parallax_layer_type)
		return ..()

	var/client/displaying_client = mymob.client
	var/atom/movable/screen/parallax_home/rock = displaying_client.parallax_rock
	if(SSlag_switch.measures[DISABLE_PARALLAX] && !HAS_TRAIT(mymob, TRAIT_BYPASS_MEASURES))
		rock.set_layer_settings(layers_to_draw = 0, draw_old_space = FALSE, animate_parallax = FALSE)
		return

	// Exact type match, not istype() - district_sky subtypes are siblings, never one another's ancestor.
	if(rock.currently_showing_custom_layer_type != parallax_layer_type)
		rock.display_custom_layers(list(new parallax_layer_type(null, null, displaying_client)))
