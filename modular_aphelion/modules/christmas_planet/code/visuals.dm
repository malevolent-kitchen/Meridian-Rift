/// The 32-frame rise plays over the opening sweep. The floor stays at y=108
/// in that sprite, then the orbit and shell can hover independently of it.
/obj/structure/christmas_snow_anomaly/proc/finish_rise(start)
	if(icon_state == "rise" && stage_start == start)
		pose()

/// The shell turns client-side. Only its size, height and core change on a beat.
/obj/structure/christmas_snow_anomaly/proc/pose()
	if(!alpha)
		return
	if(stage == "sweep" && icon_state == "drift")
		icon = 'modular_aphelion/modules/christmas_planet/icons/orbit.dmi'
		icon_state = "rise"
		pixel_x = -64
		pixel_y = -4
		etching.cast_shadow(1)
		addtimer(CALLBACK(src, PROC_REF(finish_rise), stage_start), 1.6 SECONDS, TIMER_DELETE_ME)
		return
	if(icon_state != "ice")
		icon = initial(icon)
		// Riders see the gold core individually during their release window.
		icon_state = "ice"
		pixel_x = initial(pixel_x)
	if(!managed_vis_overlays)
		// Ordinary overlays share the shell's click target, including the distant flakes.
		for(var/state in list("behind", "front"))
			var/obj/effect/overlay/vis/flurries = SSvis_overlays.add_vis_overlay(src, 'modular_aphelion/modules/christmas_planet/icons/orbit.dmi', state, layer, plane, dir, unique = TRUE)
			flurries.pixel_x = -16
			if(state == "behind")
				flurries.vis_flags |= VIS_UNDERLAY

	// Keep the shell's lower edge just above the tile as it loses layers.
	var/scale = 0.65 + 0.35 * ((3 - phase) * 6 + snow) / 18
	animate(src)
	transform = matrix().Scale(scale)
	pixel_y = -48 + round(46 * scale)
	etching.cast_shadow(scale)
	switch(stage)
		if("freeze")
			freeze_pose(scale)
		if("raise")
			var/rise_time = max(0, deadline - world.time - 0.15 SECONDS)
			pixel_z = 10
			animate(src, pixel_z = 52, time = rise_time, easing = SINE_EASING | EASE_OUT)
			animate(pixel_z = 0, time = 0.15 SECONDS, easing = QUAD_EASING | EASE_IN)
		if("slam")
			// Squash against the ground before springing back into the air.
			var/matrix/landing = matrix().Scale(scale * 1.11, scale * 0.84)
			pixel_z = -6
			transform = landing
			if(phase > 1)
				var/half_time = max(0, deadline - world.time - 0.25 SECONDS) / 2
				animate(src, pixel_z = 38, transform = matrix().Scale(scale), time = half_time, easing = SINE_EASING | EASE_OUT)
				animate(pixel_z = -6, transform = landing, time = half_time, easing = SINE_EASING | EASE_IN)
				animate(pixel_z = 7, transform = matrix().Scale(scale), time = 0.25 SECONDS, easing = QUAD_EASING | EASE_OUT)
			else
				animate(src, pixel_z = 10, transform = matrix().Scale(scale), time = 0.33 SECONDS, easing = QUAD_EASING | EASE_OUT)
		else
			pixel_z = 7
			animate(src, pixel_z = 13, time = 1.08 SECONDS, easing = SINE_EASING, loop = -1)
			animate(pixel_z = 7, time = 1.08 SECONDS, easing = SINE_EASING)

/// The usual ice sprite spins on its own. Turn a single frame instead so
/// the shell stops dead on the snap, hangs there, then drops with the crash.
/obj/structure/christmas_snow_anomaly/proc/freeze_pose(scale)
	var/static/icon/still = icon('modular_aphelion/modules/christmas_planet/icons/anomaly.dmi', "ice", SOUTH, 1)
	icon = still
	icon_state = ""
	var/elapsed = REALTIMEOFDAY - freeze_started_at
	var/rise = max(0, freeze_snap - elapsed)
	var/hold = max(0, freeze_crash - elapsed - rise)
	var/drop = max(0, freeze_release - elapsed - rise - hold)
	ice_sheet.spread_ice(rise, hold, drop)
	pixel_z = 7
	animate(src, pixel_z = 67, time = rise, easing = SINE_EASING | EASE_OUT)
	animate(time = hold)
	animate(pixel_z = 7, time = drop, easing = QUAD_EASING | EASE_IN)
	if(!rise)
		return
	// Four accelerating revolutions. Keep each arc under 180 degrees so
	// the client always interpolates in the same direction.
	var/previous = 0
	for(var/arc in 1 to 12)
		var/at = rise * sqrt(arc / 12)
		var/matrix/turning = turn(matrix().Scale(scale), arc * 120)
		if(arc == 1)
			animate(src, transform = turning, time = at, flags = ANIMATION_PARALLEL)
		else
			animate(transform = turning, time = at - previous)
		previous = at

/// A quick horizontal shudder leaves the vertical hover running.
/obj/structure/christmas_snow_anomaly/proc/recoil()
	animate(src, pixel_w = 3, time = 0.05 SECONDS, flags = ANIMATION_PARALLEL, tag = "christmas_recoil")
	animate(pixel_w = -3, time = 0.08 SECONDS)
	animate(pixel_w = 1, time = 0.06 SECONDS)
	animate(pixel_w = 0, time = 0.05 SECONDS)
	var/obj/effect/temp_visual/christmas_spray/spray = new(loc)
	spray.pixel_y += pixel_y + 52

/obj/structure/christmas_snow_anomaly/proc/reset_pose()
	animate(src)
	icon = initial(icon)
	icon_state = initial(icon_state)
	pixel_x = initial(pixel_x)
	pixel_w = initial(pixel_w)
	pixel_y = initial(pixel_y)
	pixel_z = initial(pixel_z)
	transform = null
	if(managed_vis_overlays)
		SSvis_overlays.remove_vis_overlay(src, managed_vis_overlays)
	etching?.cut_overlays()

/// One continuous sheet sits between the mapped snow and the permanent
/// snowflake. Its edges must stay visible when the center leaves the view.
/obj/effect/christmas_frozen_clearing
	name = "snow-dusted ice"
	icon = 'modular_aphelion/modules/christmas_planet/icons/frozen_clearing.dmi'
	icon_state = "ice"
	pixel_x = -320
	pixel_y = -320
	plane = FLOOR_PLANE
	layer = MID_TURF_LAYER + 0.5
	appearance_flags = PIXEL_SCALE
	anchored = TRUE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	blocks_emissive = EMISSIVE_BLOCK_NONE
	/// Radius in tiles, matching the circular edge in the sprite.
	var/const/radius = 9.5
	var/obj/effect/christmas_ice_light/frost_light

/obj/effect/christmas_frozen_clearing/Destroy(force)
	QDEL_NULL(frost_light)
	return ..()

/// A stride has traction when the center of the tile is beyond the ice.
/obj/effect/christmas_frozen_clearing/proc/covers(turf/tile)
	if(!isturf(tile) || tile.z != z || tile.loc != loc.loc)
		return FALSE
	var/dx = tile.x - x
	var/dy = tile.y - y
	return dx * dx + dy * dy <= radius * radius

/// The sprite's alpha encodes when each crystal grows, from 255 at the
/// center down to 32 at the rim. Eightfold gain leaves all the ice opaque
/// at full reach and the snow beyond the circle visible throughout.
/obj/effect/christmas_frozen_clearing/proc/ice_color(offset)
	return list(
		1, 0, 0, 0,
		0, 1, 0, 0,
		0, 0, 1, 0,
		0, 0, 0, 8,
		0, 0, 0, offset,
	)

/// The floor and light share the boss's remaining animation times, even on a late tick.
/obj/effect/christmas_frozen_clearing/proc/spread_ice(rise, hold, drop)
	if(frost_light)
		return
	color = ice_color(-8)
	animate(src, color = ice_color(0), time = rise)
	frost_light = new(loc)
	// Cool the clearing up to the snap, brighten the cracks until the crash,
	// then settle into a softer blue as the shell lands.
	animate(frost_light, alpha = 165, time = rise, easing = SINE_EASING | EASE_IN)
	animate(color = "#d4faff", alpha = 210, time = hold, easing = QUAD_EASING | EASE_IN)
	animate(color = "#70baff", alpha = 125, time = drop, easing = SINE_EASING | EASE_OUT)

/obj/effect/christmas_frozen_clearing/proc/thaw()
	var/duration = 1.2 SECONDS
	animate(src, color = ice_color(-8), time = duration)
	if(frost_light)
		animate(frost_light, alpha = 0, time = duration)
	QDEL_IN(src, duration)

/// Reuse the sheet's radial alpha on the lighting plane. One fading circle
/// lights everyone on the ice without changing the village's ambient light.
/obj/effect/christmas_ice_light
	name = "glacial light"
	icon = /obj/effect/christmas_frozen_clearing::icon
	icon_state = /obj/effect/christmas_frozen_clearing::icon_state
	pixel_x = /obj/effect/christmas_frozen_clearing::pixel_x
	pixel_y = /obj/effect/christmas_frozen_clearing::pixel_y
	plane = LIGHTING_PLANE
	layer = LIGHTING_ABOVE_ALL
	blend_mode = BLEND_OVERLAY
	appearance_flags = PIXEL_SCALE
	anchored = TRUE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	blocks_emissive = EMISSIVE_BLOCK_NONE
	color = "#549fff"
	alpha = 0

/obj/effect/overlay/christmas_ice_prison
	name = "ice crystal"
	icon = 'modular_aphelion/modules/christmas_planet/icons/ice_prison.dmi'
	icon_state = "freeze"
	pixel_x = -24
	pixel_y = -16
	vis_flags = VIS_INHERIT_PLANE
	appearance_flags = TILE_BOUND | PIXEL_SCALE | RESET_COLOR | RESET_TRANSFORM | KEEP_APART
	layer = ABOVE_ALL_MOB_LAYER
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	blocks_emissive = EMISSIVE_BLOCK_NONE

/// Both the etching and the shadow remain on the ground during the lift.
/obj/effect/christmas_snowflake
	name = "snowflake"
	icon = 'modular_aphelion/modules/christmas_planet/icons/clearing.dmi'
	icon_state = "etched"
	appearance_flags = PIXEL_SCALE
	pixel_x = -208
	pixel_y = -208
	plane = FLOOR_PLANE
	layer = HIGH_TURF_LAYER
	anchored = TRUE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

/obj/effect/christmas_snowflake/proc/cast_shadow(scale)
	cut_overlays()
	var/mutable_appearance/shade = mutable_appearance('modular_aphelion/modules/christmas_planet/icons/shadow.dmi', "core")
	shade.pixel_x = 176
	shade.pixel_y = 208
	shade.transform = matrix().Scale(scale, 1)
	add_overlay(shade)

/// Each ball swells over the core, then travels to a fixed mark. Keep the
/// visual and the collision tests on the same clock, even on late ticks.
/obj/effect/christmas_snowball
	name = "packed snowball"
	icon = 'modular_aphelion/modules/christmas_planet/icons/bank_example.dmi'
	icon_state = "snowball"
	layer = ABOVE_ALL_MOB_LAYER
	anchored = TRUE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	pixel_z = 48
	/// Unchanging line of fire, ending on the marked tile.
	var/list/path
	/// Last tile checked for an interception.
	var/checked = 0
	var/launch_at
	var/const/travel = 0.6 SECONDS
	var/obj/effect/christmas_target/spot

/obj/effect/christmas_snowball/Initialize(mapload, turf/aim, windup = 0.4 SECONDS)
	. = ..()
	if(!aim)
		return INITIALIZE_HINT_QDEL
	path = get_line(src, aim)
	if(aim != loc)
		path.Cut(1, 2)
	spot = new(aim)
	launch_at = world.time + windup
	transform = matrix().Scale(0.4)
	animate(src, transform = matrix().Scale(1.5), time = windup)
	animate(pixel_w = (aim.x - x) * ICON_SIZE_X, pixel_z = (aim.y - y) * ICON_SIZE_Y + 10, time = travel)
	animate(spot, transform = matrix().Scale(0.5), time = windup + travel)

/obj/effect/christmas_snowball/Destroy(force)
	QDEL_NULL(spot)
	return ..()

/// Snow blows around the edge of the blast radius. Only the dark
/// spot under the icicle grows. The landing tile never follows the rider.
/obj/effect/christmas_fall
	name = "icicle shadow"
	icon = 'modular_aphelion/modules/christmas_planet/icons/warning.dmi'
	icon_state = "scatter"
	pixel_x = -64
	pixel_y = -64
	layer = BELOW_MOB_LAYER
	anchored = TRUE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	/// Moving point above the marker.
	var/obj/effect/christmas_clump/clump
	/// Growing shadow at the center.
	var/obj/effect/christmas_target/spot
	/// Radius in tiles, shared by the wind and its warning ring.
	var/const/blast_radius = 4.5

/obj/effect/christmas_fall/Initialize(mapload, hang_time)
	. = ..()
	// The original warning is five tiles wide.
	transform = matrix().Scale(blast_radius / 2.5)
	spot = new(loc)
	spot.transform = matrix().Scale(0.6)
	animate(spot, transform = matrix(), time = max(0, hang_time))
	clump = new(loc)
	var/mutable_appearance/flakes = mutable_appearance(clump.icon, "flakes")
	flakes.pixel_x = 56
	flakes.pixel_y = 80
	add_overlay(flakes)
	animate(clump, pixel_z = 84, time = 0.29 SECONDS, easing = QUAD_EASING | EASE_OUT)
	animate(pixel_z = 84, time = max(0, hang_time - 0.77 SECONDS))
	animate(pixel_z = 0, time = 0.48 SECONDS, easing = QUAD_EASING | EASE_IN)

/obj/effect/christmas_fall/proc/land()
	QDEL_NULL(spot)
	cut_overlays()
	// The tip sticks just below the snow for a moment.
	animate(clump, pixel_z = -10, time = 0, flags = ANIMATION_END_NOW)
	QDEL_IN(clump, 0.09 SECONDS)
	clump = null
	var/obj/effect/temp_visual/christmas_puff/burst = new(loc)
	burst.transform = matrix().Scale(blast_radius / 3.5)
	name = "loose powder"
	icon = 'modular_aphelion/modules/christmas_planet/icons/winter.dmi'
	icon_state = "drift"
	pixel_x = -16
	pixel_y = -13
	transform = matrix().Scale(0.56)
	var/mutable_appearance/gleam = mutable_appearance('modular_aphelion/modules/christmas_planet/icons/icicle.dmi', "gleam")
	gleam.pixel_x = 8
	gleam.pixel_y = 12
	add_overlay(gleam)

/obj/effect/christmas_fall/Destroy(force)
	QDEL_NULL(spot)
	QDEL_NULL(clump)
	return ..()

/obj/effect/christmas_target
	name = "shadow"
	icon = 'modular_aphelion/modules/christmas_planet/icons/target.dmi'
	icon_state = "shadow"
	pixel_x = -20
	pixel_y = -4
	anchored = TRUE
	layer = BELOW_MOB_LAYER
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

/// The tip at (24,111) lands at the center of the 32-pixel tile.
/obj/effect/christmas_clump
	name = "falling icicle"
	icon = 'modular_aphelion/modules/christmas_planet/icons/icicle.dmi'
	icon_state = "tremble"
	pixel_x = -8
	pixel_y = 16
	pixel_z = 204
	anchored = TRUE
	layer = ABOVE_MOB_LAYER
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

/// The burst and the wind shield both start at #bedef9. Stretch the
/// shading to the snowbank's #91adcf, keeping the white crests and alpha.
/proc/christmas_burst_tint()
	return list(
		1.83, 1.37, 0.80, 0,
		0, 0, 0, 0,
		0, 0, 0, 0,
		0, 0, 0, 1,
		-0.80, -0.34, 0.215, 0,
	)

/// A landing scatters the village powder in all directions. The wind shield
/// instead sends a narrow stream back along the incoming attack.
/obj/effect/temp_visual/christmas_puff
	name = "blowing powder"
	// These broad translucent sprites should receive lighting without
	// casting the game plane's dark contact shadow across the snow.
	plane = MASSIVE_OBJ_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	icon = 'modular_aphelion/modules/christmas_planet/icons/burst.dmi'
	icon_state = "puff"
	pixel_x = -96
	pixel_y = -96
	duration = 0.75 SECONDS
	randomdir = FALSE

/obj/effect/temp_visual/christmas_puff/Initialize(mapload, direction)
	color = christmas_burst_tint()
	if(direction)
		duration = 0.55 SECONDS
		icon = 'modular_aphelion/modules/christmas_planet/icons/powder.dmi'
		icon_state = "powder"
		var/bearing = dir2angle(direction) - 90
		transform = turn(matrix(), bearing)
		pixel_x = -64 + round(100 * cos(bearing))
		pixel_y = -16 + 56 - round(100 * sin(bearing))
		animate(src, alpha = 0, time = duration, easing = QUAD_EASING | EASE_IN)
	return ..()

/obj/effect/temp_visual/christmas_spray
	name = "flying snow"
	plane = MASSIVE_OBJ_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	icon = 'modular_aphelion/modules/christmas_planet/icons/burst.dmi'
	icon_state = "spray"
	pixel_x = -96
	pixel_y = -96
	duration = 0.6 SECONDS
	randomdir = FALSE

/obj/effect/temp_visual/christmas_wave
	name = "snow shockwave"
	plane = MASSIVE_OBJ_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	icon = 'modular_aphelion/modules/christmas_planet/icons/burst.dmi'
	icon_state = "wave"
	pixel_x = -96
	pixel_y = -96
	duration = 0.8 SECONDS
	randomdir = FALSE

/obj/effect/temp_visual/christmas_wave/Initialize(mapload)
	. = ..()
	color = christmas_burst_tint()
	new /obj/effect/temp_visual/christmas_puff(loc)
	new /obj/effect/temp_visual/christmas_spray(loc)
	transform = matrix().Scale(0.6)
	animate(src, transform = matrix().Scale(3.6), alpha = 0, time = duration)

/obj/effect/christmas_spinner
	name = "spinning Christmas tree"
	desc = "It spins menacingly!"
	icon = 'modular_aphelion/modules/christmas_planet/icons/fir.dmi'
	icon_state = "whirl"
	pixel_x = -16
	pixel_y = 6
	animate_movement = NO_STEPS
	anchored = TRUE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	layer = ABOVE_MOB_LAYER
	/// Whether the branches can bat a launched rider into the core.
	var/batting = FALSE
	/// Mirror the entire tree, including its branch trails, for the opposite bank.
	var/spin_direction = 1

/obj/effect/christmas_spinner/proc/set_spin(spin, active)
	if(spin != spin_direction)
		spin_direction = spin
		transform = matrix().Scale(spin, 1)
	if(active == batting)
		return
	batting = active
	if(!active)
		cut_overlays()
		return
	var/mutable_appearance/streaks = mutable_appearance('modular_aphelion/modules/christmas_planet/icons/branches.dmi', "spin", ABOVE_MOB_LAYER, src, ABOVE_LIGHTING_PLANE)
	streaks.pixel_x = -8
	streaks.pixel_y = 14
	add_overlay(streaks)

/// Short, fading tracks mark which way the trunk is crossing the clearing.
/obj/effect/temp_visual/christmas_track
	icon = 'modular_aphelion/modules/christmas_planet/icons/snow_wind.dmi'
	icon_state = "track"
	randomdir = FALSE
	duration = 0.7 SECONDS
	layer = BELOW_MOB_LAYER
	blocks_emissive = EMISSIVE_BLOCK_NONE

/obj/effect/temp_visual/christmas_track/Initialize(mapload)
	. = ..()
	animate(src, alpha = 0, time = duration)
