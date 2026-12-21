/// Overlapping fans and weather share a quiet bed. A pressure release or spell
/// can still cut through it. No timers or sound channels are held by the turf.
/client
	/// This cooldown ends 2.3 seconds after the client hears a fan or breeze.
	COOLDOWN_DECLARE(wind_ambience_cooldown)
	/// This cooldown ends 1.4 seconds after the client hears a gust, pressure release or spell.
	COOLDOWN_DECLARE(wind_gust_cooldown)

/// A one-tile throat resonates only along an open axis. Sample the current
/// LINDA edges so an open side door immediately relieves the constriction.
/turf/open/proc/wind_voice(direction, strength, kind)
	switch(kind)
		if("breeze")
			return strength > 1 ? 'modular_aphelion/modules/vinde/sound/squall.ogg' : 'modular_aphelion/modules/vinde/sound/breeze.ogg'
		if("draw")
			return 'modular_aphelion/modules/vinde/sound/draw.ogg'
		if("vortex")
			return 'modular_aphelion/modules/vinde/sound/vortex.ogg'
	var/narrow = (direction in GLOB.cardinals) && atmos_adjacent_turfs?[get_step(src, direction)] \
		&& !atmos_adjacent_turfs[get_step(src, turn(direction, 90))] \
		&& !atmos_adjacent_turfs[get_step(src, turn(direction, -90))]
	if(kind == "fan")
		return narrow ? 'modular_aphelion/modules/vinde/sound/duct.ogg' : 'modular_aphelion/modules/vinde/sound/fan.ogg'
	if(narrow)
		return 'modular_aphelion/modules/vinde/sound/whistle.ogg'
	if(kind == "door")
		return 'modular_aphelion/modules/vinde/sound/release.ogg'
	return 'modular_aphelion/modules/vinde/sound/gust.ogg'

/// One short, spatial cue per source pulse. Check the same direct air path as
/// a cast, including closed glass doors that a visual range check would miss.
/turf/open/proc/wind_sound(direction, strength, kind, sound_file)
	if(strength <= 0 || air?.return_pressure() <= SOUND_MINIMUM_PRESSURE)
		return
	var/ambient = kind == "fan" || kind == "breeze"
	var/reach = ambient ? 8 : 6 + strength
	var/sound/clip
	var/channel
	for(var/mob/listener in SSspatial_grid.orthogonal_range_search(src, SPATIAL_GRID_CONTENTS_TYPE_CLIENTS, reach))
		var/client/player = listener.client
		if(!player?.prefs || !(ambient ? COOLDOWN_FINISHED(player, wind_ambience_cooldown) : COOLDOWN_FINISHED(player, wind_gust_cooldown)))
			continue
		var/turf/ground = get_turf(listener)
		if(!ground || get_dist_euclidean(src, ground) >= reach || !wind_path_to(ground))
			continue
		if(!clip)
			clip = sound(sound_file || wind_voice(direction, strength, kind))
			channel = SSsounds.random_available_channel()
			// Small pitch changes without consuming the random stream that drives flight.
			clip.frequency = 44100 + (strength - 2) * 1100 + ((world.time + x + y) % 17 - 8) * 125
		if(!listener.playsound_local(src, vol = ambient ? 8 + 3 * strength : 12 + 6 * strength, sound_to_use = clip, channel = channel, \
			max_distance = reach, falloff_distance = 1, falloff_exponent = 1.4, min_volume = 0, volume_preference = /datum/preference/numeric/volume/sound_ambience_volume))
			continue
		if(ambient)
			COOLDOWN_START(player, wind_ambience_cooldown, 2.3 SECONDS)
		else
			COOLDOWN_START(player, wind_gust_cooldown, 1.4 SECONDS)
