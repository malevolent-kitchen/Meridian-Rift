// Gas preset keys, and the record-block keys /datum/apartment_environment serializes itself under.
#define APARTMENT_GAS_STANDARD "standard"
#define APARTMENT_GAS_NITROGEN "nitrogen"
#define APARTMENT_GAS_PLASMA "plasma"

#define APARTMENT_ENV_BREAKER "breaker"
#define APARTMENT_ENV_GAS_PRESET "gas_preset"
#define APARTMENT_ENV_TEMPERATURE "temperature"
#define APARTMENT_ENV_LIGHTS "lights"

// Composition only - the target temperature is applied to the parsed result instead of being baked into the
// string, so SSair.parse_gas_string()'s own cache stays at one entry per preset however many temperatures
// players pick. All three carry the same total moles as OPENTURF_DEFAULT_ATMOS, so switching preset doesn't
// change the unit's pressure.
GLOBAL_LIST_INIT(apartment_gas_presets, list(
	APARTMENT_GAS_STANDARD = GAS_O2 + "=22;" + GAS_N2 + "=82",
	APARTMENT_GAS_NITROGEN = GAS_N2 + "=104",
	APARTMENT_GAS_PLASMA = GAS_PLASMA + "=104",
))

// Dimmer positions, as absolute list(light_range, light_power) rather than a multiple of whatever the fixture
// was mapped with. Perceived brightness in a room is driven mostly by range, and mapped ranges run from 2.4
// (/obj/machinery/light/small/dim) to 7.5 (the base fixture) - scaling each fixture by its own default would
// mean the same setting looked different on every lamp, and the readout would say nothing. Level 4 matches the
// standard fixture, so it reads as "normal".
GLOBAL_LIST_INIT(apartment_light_levels, list(
	list(2.5, 0.40),
	list(4.0, 0.60),
	list(5.5, 0.75),
	list(7.5, 0.90),
	list(9.0, 1.10),
))

/// The lighting/power/climate state of one loaded apartment, owned by that unit's own area and driven by the
/// wall panels inside it. Created by SSapartments.apply_apartment_environment() on every load, from the
/// owner's record; serialized straight back out on every save.
/datum/apartment_environment
	/// The loaded apartment - a /datum/district_slot or a /datum/turf_reservation/condo.
	var/container
	/// The unit's own area. Interior templates are not UNIQUE_AREA, so each load stamps a fresh instance over
	/// its own footprint - which is what makes the breaker's power channels unit-scoped rather than block-wide.
	var/area/misc/condo/unit_area
	var/breaker_on = TRUE
	/// The committed mix and temperature - what the unit actually holds, and the only pair that serializes.
	var/gas_preset = APARTMENT_GAS_STANDARD
	var/temperature = T20C
	/// What the panel's dial and mix buttons are currently showing. Copied over the committed pair only when a
	/// cycle is started, so a preset somebody dialled in and walked away from never survives a reload.
	var/pending_gas_preset = APARTMENT_GAS_STANDARD
	var/pending_temperature = T20C
	/// "x,y,dir" -> list("on"/"color"/"level"), holding only fixtures that differ from their type defaults.
	var/list/light_settings = list()
	/// "x,y,dir" -> WEAKREF(/obj/machinery/light). Built lazily - an apartment nobody has configured never
	/// pays for the footprint walk.
	var/list/light_refs
	/// Precomputed intermediate mixes for an in-flight climate cycle, consumed one per step.
	var/list/datum/gas_mixture/climate_steps
	var/climate_step_index = 0
	var/climate_timer_id

/datum/apartment_environment/New(new_container, area/misc/condo/new_area)
	. = ..()
	container = new_container
	unit_area = new_area
	RegisterSignal(unit_area, COMSIG_AREA_POWER_CHANGE, PROC_REF(on_area_power_change))

/datum/apartment_environment/Destroy()
	cancel_climate_cycle()
	if(unit_area)
		UnregisterSignal(unit_area, COMSIG_AREA_POWER_CHANGE)
	unit_area = null
	container = null
	light_refs = null
	return ..()

// ---------------------------------------------------------------------------------------------------------
// Serialization
// ---------------------------------------------------------------------------------------------------------

/// This unit's state as a record block, or null when everything is still at its default - an untouched
/// apartment writes nothing, so its next load has nothing to apply.
/datum/apartment_environment/proc/serialize()
	var/list/data = list()
	if(!breaker_on)
		data[APARTMENT_ENV_BREAKER] = FALSE
	if(gas_preset != APARTMENT_GAS_STANDARD)
		data[APARTMENT_ENV_GAS_PRESET] = gas_preset
	if(temperature != T20C)
		data[APARTMENT_ENV_TEMPERATURE] = temperature
	if(length(light_settings))
		data[APARTMENT_ENV_LIGHTS] = deep_copy_list(light_settings)
	return length(data) ? data : null

/// Restores state from a record block, revalidating every field - the file on disk is never trusted.
/datum/apartment_environment/proc/deserialize(list/data)
	breaker_on = TRUE
	gas_preset = APARTMENT_GAS_STANDARD
	temperature = T20C
	light_settings = list()
	light_refs = null
	if(!islist(data))
		sync_pending_climate()
		return

	breaker_on = (data[APARTMENT_ENV_BREAKER] != FALSE)

	var/saved_preset = data[APARTMENT_ENV_GAS_PRESET]
	if(istext(saved_preset) && GLOB.apartment_gas_presets[saved_preset])
		gas_preset = saved_preset

	var/saved_temperature = data[APARTMENT_ENV_TEMPERATURE]
	if(isnum(saved_temperature))
		temperature = clamp(saved_temperature, APARTMENT_CLIMATE_MIN_TEMP, APARTMENT_CLIMATE_MAX_TEMP)

	sync_pending_climate()

	var/list/saved_lights = data[APARTMENT_ENV_LIGHTS]
	if(!islist(saved_lights))
		return
	for(var/fixture_key in saved_lights)
		var/list/sanitized = sanitize_light_entry(saved_lights[fixture_key])
		if(sanitized)
			light_settings[fixture_key] = sanitized

/datum/apartment_environment/proc/sync_pending_climate()
	pending_gas_preset = gas_preset
	pending_temperature = temperature

/// Whether the dial is showing something the unit isn't holding yet.
/datum/apartment_environment/proc/climate_pending()
	return pending_gas_preset != gas_preset || pending_temperature != temperature

/// A saved or client-supplied light entry reduced to values this system will actually act on, or null if
/// nothing in it survived.
/datum/apartment_environment/proc/sanitize_light_entry(list/entry)
	if(!islist(entry))
		return null
	var/list/sanitized = list()
	if(entry["on"] == FALSE)
		sanitized["on"] = FALSE
	var/entry_color = condo_sanitize_lamp_color(entry["color"])
	if(entry_color)
		sanitized["color"] = entry_color
	if(isnum(entry["level"]))
		var/entry_level = round(entry["level"])
		if(entry_level >= 1 && entry_level <= APARTMENT_LIGHT_LEVELS)
			sanitized["level"] = entry_level
	return length(sanitized) ? sanitized : null

// ---------------------------------------------------------------------------------------------------------
// Fixture cache
// ---------------------------------------------------------------------------------------------------------

/// A fixture's stable identity across save/load: its offset in the same bottom-left coordinate space
/// restore_apartment_objects() restores into, plus dir, since two fixtures can share a tile facing
/// different walls.
/datum/apartment_environment/proc/fixture_key(obj/machinery/light/fixture, turf/bottom_left)
	var/turf/fixture_turf = get_turf(fixture)
	if(!fixture_turf || !bottom_left)
		return null
	return "[fixture_turf.x - bottom_left.x],[fixture_turf.y - bottom_left.y],[fixture.dir]"

/// Walks the footprint once and caches every light fixture in it, so the panel UI never has to.
/datum/apartment_environment/proc/rebuild_fixture_cache()
	light_refs = list()
	var/turf/bottom_left = SSapartments.get_apartment_bottom_left(container)
	if(!bottom_left)
		return
	for(var/turf/footprint_turf as anything in SSapartments.get_apartment_turfs(container))
		for(var/obj/machinery/light/fixture in footprint_turf)
			var/found_key = fixture_key(fixture, bottom_left)
			if(found_key)
				light_refs[found_key] = WEAKREF(fixture)

/datum/apartment_environment/proc/ensure_fixture_cache()
	if(isnull(light_refs))
		rebuild_fixture_cache()

/datum/apartment_environment/proc/resolve_fixture(fixture_key)
	var/datum/weakref/fixture_ref = light_refs?[fixture_key]
	var/obj/machinery/light/fixture = fixture_ref?.resolve()
	if(!fixture)
		light_refs -= fixture_key
	return fixture

// ---------------------------------------------------------------------------------------------------------
// Application
// ---------------------------------------------------------------------------------------------------------

/// Puts the unit into the state this datum currently describes. Every step is a no-op when its own slice of
/// the state is still at its default, so a freshly loaded, unconfigured apartment costs a handful of
/// comparisons and no footprint walk at all.
/datum/apartment_environment/proc/apply_all()
	apply_breaker()
	if(length(light_settings))
		ensure_fixture_cache()
		apply_lights()
	apply_climate_instant()

/// The breaker, as the unit area's own power channels. requires_power gates /area/proc/powered() ahead of the
/// per-channel flags, so it has to move too or the channels are never consulted; the resulting power_change()
/// broadcast is what actually depowers each machine, through the engine's own handling.
/datum/apartment_environment/proc/apply_breaker()
	if(!unit_area)
		return
	if(unit_area.power_equip == breaker_on && unit_area.requires_power == !breaker_on)
		return
	unit_area.power_equip = breaker_on
	unit_area.power_light = breaker_on
	unit_area.power_environ = breaker_on
	unit_area.requires_power = !breaker_on
	unit_area.power_change()

/// Re-asserts per-fixture state after anything broadcast an area power change - a mapped light switch, or our
/// own breaker. Deferred a tick because handler order within one broadcast isn't guaranteed, and the lights'
/// own handlers have to land first.
/datum/apartment_environment/proc/on_area_power_change(datum/source)
	SIGNAL_HANDLER
	if(!length(light_settings))
		return
	addtimer(CALLBACK(src, PROC_REF(apply_lights)), 0, TIMER_UNIQUE | TIMER_OVERRIDE)

/// Walks the saved settings rather than the fixtures - a fixture with no entry is left exactly as the
/// template load and the object restore made it.
/datum/apartment_environment/proc/apply_lights()
	if(!length(light_settings))
		return
	ensure_fixture_cache()
	var/master_on = breaker_on && unit_area?.lightswitch
	for(var/fixture_key in light_settings)
		var/obj/machinery/light/fixture = resolve_fixture(fixture_key)
		if(fixture)
			apply_fixture(fixture, light_settings[fixture_key], master_on)

/// Writes one fixture's wanted colour/brightness/on state, updating it only if something actually moved.
/// `on` is written directly rather than through set_on(), whose own update() call would schedule the delayed
/// turn-on and then race the instant update below.
/datum/apartment_environment/proc/apply_fixture(obj/machinery/light/fixture, list/settings, master_on)
	var/wanted_atom_color = settings?["color"]
	var/wanted_colour = wanted_atom_color || initial(fixture.bulb_colour)
	// Guarded rather than indexed directly: level 0 means "leave it as mapped", and DM lists have no index 0.
	var/wanted_level = settings?["level"]
	var/list/level = wanted_level ? GLOB.apartment_light_levels[wanted_level] : null
	var/wanted_range = level ? level[1] : initial(fixture.brightness)
	var/wanted_power = level ? level[2] : initial(fixture.bulb_power)
	var/wanted_on = master_on && (settings?["on"] != FALSE) && fixture.status == LIGHT_OK

	var/changed = FALSE
	if(fixture.bulb_colour != wanted_colour)
		fixture.bulb_colour = wanted_colour
		changed = TRUE
	if(fixture.brightness != wanted_range)
		fixture.brightness = wanted_range
		changed = TRUE
	// The atom colour has to move with it - it wins over nightshift, which would otherwise walk the bulb
	// colour back on its next update.
	if(fixture.color != wanted_atom_color)
		fixture.color = wanted_atom_color
		changed = TRUE
	if(fixture.bulb_power != wanted_power)
		fixture.bulb_power = wanted_power
		changed = TRUE
	if(fixture.on != wanted_on)
		fixture.on = wanted_on
		changed = TRUE

	if(changed)
		fixture.update(trigger = FALSE, instant = TRUE, play_sound = FALSE)

// ---------------------------------------------------------------------------------------------------------
// Climate
// ---------------------------------------------------------------------------------------------------------

/// The mix this unit is meant to hold, built from the preset allowlist - never from a stored string.
/datum/apartment_environment/proc/build_target_mix()
	var/composition = GLOB.apartment_gas_presets[gas_preset] || GLOB.apartment_gas_presets[APARTMENT_GAS_STANDARD]
	var/datum/gas_mixture/target = SSair.parse_gas_string(composition, /datum/gas_mixture/turf)
	target.temperature = temperature
	target.temperature_archived = temperature
	return target

/// Whether the selected preset is the one an ordinary crewmember can breathe - the panel warns on the rest.
/datum/apartment_environment/proc/preset_is_breathable()
	return gas_preset == APARTMENT_GAS_STANDARD

/datum/apartment_environment/proc/at_climate_default()
	return gas_preset == APARTMENT_GAS_STANDARD && temperature == T20C

/// The turfs that make up this unit's breathable volume. Deliberately excludes open turfs that are sealed on
/// every side - a door tile under its fan, or a full-tile window - since those aren't part of the room's air
/// and filling them only paints a gas overlay across the fixture standing there.
/datum/apartment_environment/proc/open_footprint_turfs()
	var/list/turf/open/open_turfs = list()
	var/list/turf/open/isolated_turfs = list()
	for(var/turf/footprint_turf as anything in SSapartments.get_apartment_turfs(container))
		if(!isopenturf(footprint_turf))
			continue
		var/turf/open/open_turf = footprint_turf
		if(!open_turf.air)
			continue
		if(!length(open_turf.atmos_adjacent_turfs))
			isolated_turfs += open_turf
			continue
		open_turfs += open_turf
	// Adjacency comes from ChangeTurf/AfterChange rather than SSair's own init pass, which never runs for a
	// district z-level. If none of it is built yet, fill everything rather than silently filling nothing.
	return length(open_turfs) ? open_turfs : isolated_turfs

/// The load-time path: one uniform write, restoring a state the unit already held when it was saved. No
/// SSair.add_to_active() here - the fill is uniform, so there is nothing to equalise until something disturbs
/// it, and activating a whole footprint on every apartment load is the cost this avoids. Skipped outright at
/// the default, where the turfs' own initial_gas_mix already produced this.
/datum/apartment_environment/proc/apply_climate_instant()
	if(at_climate_default())
		return
	var/datum/gas_mixture/target = build_target_mix()
	for(var/turf/open/open_turf as anything in open_footprint_turfs())
		open_turf.air.copy_from(target)
		// copy_from() zeroes moles_archive and leaves temperature_archived stale, and share() transfers gas from
		// the archive alone - a turf shared before its next archive() would dump its whole mole count across the
		// boundary. Re-archiving here keeps the snapshot consistent with what we just wrote.
		LINDA_CYCLE_ARCHIVE(open_turf)
		// Writing air directly never refreshes the gas overlays - only process_cell() and the assume_air()/
		// remove_air() helpers do, and neither runs here.
		open_turf.update_visuals()

/// The interactive path: a visible purge-and-fill toward the same target. The ten intermediate mixes are
/// lerped once here, so each step is a flat copy across the footprint with no per-turf maths.
/datum/apartment_environment/proc/begin_climate_cycle()
	if(SSapartments.is_apartment_unload_in_progress(container))
		return FALSE
	if(!climate_pending())
		return FALSE
	cancel_climate_cycle()
	gas_preset = pending_gas_preset
	temperature = pending_temperature
	SSapartments.mark_apartment_dirty(container, "environment_climate_committed")
	var/list/turf/open/open_turfs = open_footprint_turfs()
	if(!length(open_turfs))
		return TRUE
	var/datum/gas_mixture/start = open_turfs[1].air.copy()
	var/datum/gas_mixture/target = build_target_mix()
	climate_steps = list()
	for(var/step in 1 to APARTMENT_CLIMATE_STEPS)
		climate_steps += blend_mixes(start, target, step / APARTMENT_CLIMATE_STEPS)
	climate_step_index = 0
	schedule_climate_step()
	return TRUE

/// Each step books the next one rather than looping a single timer - cancelling is then just dropping a
/// pending timer, with none of TIMER_LOOP's re-entry rules to hold to.
/datum/apartment_environment/proc/schedule_climate_step()
	climate_timer_id = addtimer(CALLBACK(src, PROC_REF(advance_climate_cycle)), APARTMENT_CLIMATE_STEP_TIME, TIMER_STOPPABLE)

/datum/apartment_environment/proc/advance_climate_cycle()
	climate_timer_id = null
	climate_step_index++
	var/datum/gas_mixture/step_mix = climate_steps?[climate_step_index]
	if(!step_mix)
		cancel_climate_cycle()
		return
	// Re-resolved per step so construction part-way through can't leave this holding a replaced turf.
	var/finished = climate_step_index >= length(climate_steps)
	for(var/turf/open/open_turf as anything in open_footprint_turfs())
		open_turf.air.copy_from(step_mix)
		// See apply_climate_instant() - copy_from() leaves the archive inconsistent with the air we just wrote.
		LINDA_CYCLE_ARCHIVE(open_turf)
		open_turf.update_visuals()
		// Handed back to LINDA once the fill is done, so the result is simulated like any other air: it
		// equalises, reacts, and drains through a breach instead of sitting there inertly.
		if(finished)
			SSair.add_to_active(open_turf)
	if(finished)
		cancel_climate_cycle()
		return
	schedule_climate_step()

/datum/apartment_environment/proc/cancel_climate_cycle()
	if(climate_timer_id)
		deltimer(climate_timer_id)
		climate_timer_id = null
	climate_steps = null
	climate_step_index = 0

/// Turfs on this unit's footprint that touch atmos outside it - the reason a chosen mix would drain away.
/// Reads each turf's already-cached adjacency rather than re-deriving anything.
/datum/apartment_environment/proc/seal_breaches()
	var/list/turf/footprint = SSapartments.get_apartment_turfs(container)
	if(!length(footprint))
		return 0
	var/list/inside = list()
	for(var/turf/footprint_turf as anything in footprint)
		inside[footprint_turf] = TRUE
	var/breaches = 0
	for(var/turf/open/open_turf as anything in open_footprint_turfs())
		for(var/turf/neighbor as anything in open_turf.atmos_adjacent_turfs)
			if(!inside[neighbor])
				breaches++
				break
	return breaches

/datum/apartment_environment/proc/blend_mixes(datum/gas_mixture/start, datum/gas_mixture/target, ratio)
	var/datum/gas_mixture/blended = new /datum/gas_mixture/turf()
	var/list/blended_moles = blended.moles
	for(var/gas_path in start.moles)
		blended_moles[gas_path] = start.moles[gas_path] * (1 - ratio)
	for(var/gas_path in target.moles)
		blended_moles[gas_path] = (blended_moles[gas_path] || 0) + target.moles[gas_path] * ratio
	blended.temperature = start.temperature * (1 - ratio) + target.temperature * ratio
	blended.temperature_archived = blended.temperature
	blended.garbage_collect()
	return blended

// ---------------------------------------------------------------------------------------------------------
// Panel-facing mutation
// ---------------------------------------------------------------------------------------------------------

/datum/apartment_environment/proc/set_breaker(new_state)
	if(SSapartments.is_apartment_unload_in_progress(container))
		return FALSE
	new_state = !!new_state
	if(breaker_on == new_state)
		return FALSE
	breaker_on = new_state
	if(!breaker_on)
		cancel_climate_cycle()
	apply_breaker()
	SSapartments.mark_apartment_dirty(container, "environment_breaker")
	return TRUE

/// The master lighting toggle, doing the same job a mapped light switch does - including refreshing any that
/// share this unit, so panel and switch never disagree about which way they are pointing.
/datum/apartment_environment/proc/set_lights_master(state)
	if(SSapartments.is_apartment_unload_in_progress(container))
		return FALSE
	state = !!state
	if(!unit_area || unit_area.lightswitch == state)
		return FALSE
	unit_area.lightswitch = state
	unit_area.update_appearance()
	for(var/obj/machinery/light_switch/unit_switch as anything in SSmachines.get_machines_by_type_and_subtypes(/obj/machinery/light_switch))
		if(unit_switch.area != unit_area)
			continue
		unit_switch.update_appearance()
		SEND_SIGNAL(unit_switch, COMSIG_LIGHT_SWITCH_SET, state)
	unit_area.power_change()
	return TRUE

/// Merges a partial change into one fixture's entry and applies it. Passing null for a field clears it back
/// to that fixture type's own default, which drops the entry entirely once nothing is left in it.
/datum/apartment_environment/proc/update_fixture(fixture_key, list/changes)
	if(SSapartments.is_apartment_unload_in_progress(container))
		return FALSE
	var/obj/machinery/light/fixture = resolve_fixture(fixture_key)
	if(!fixture)
		return FALSE
	var/list/existing = light_settings[fixture_key]
	var/list/merged = existing ? existing.Copy() : list()
	for(var/field in changes)
		merged[field] = changes[field]
	var/list/sanitized = sanitize_light_entry(merged)
	if(deep_compare_list(existing, sanitized))
		return FALSE
	if(sanitized)
		light_settings[fixture_key] = sanitized
	else
		light_settings -= fixture_key
	apply_fixture(fixture, sanitized, breaker_on && unit_area?.lightswitch)
	SSapartments.mark_apartment_dirty(container, "environment_fixture")
	return TRUE

/datum/apartment_environment/proc/set_gas_preset(new_preset)
	if(SSapartments.is_apartment_unload_in_progress(container))
		return FALSE
	if(!GLOB.apartment_gas_presets[new_preset] || pending_gas_preset == new_preset)
		return FALSE
	pending_gas_preset = new_preset
	return TRUE

/datum/apartment_environment/proc/set_temperature(new_temperature)
	if(SSapartments.is_apartment_unload_in_progress(container))
		return FALSE
	if(!isnum(new_temperature))
		return FALSE
	new_temperature = clamp(round(new_temperature, APARTMENT_CLIMATE_TEMP_STEP), APARTMENT_CLIMATE_MIN_TEMP, APARTMENT_CLIMATE_MAX_TEMP)
	if(pending_temperature == new_temperature)
		return FALSE
	pending_temperature = new_temperature
	return TRUE

// ---------------------------------------------------------------------------------------------------------
// UI data
// ---------------------------------------------------------------------------------------------------------

/datum/apartment_environment/proc/fixtures_ui_data()
	ensure_fixture_cache()
	var/list/fixtures = list()
	for(var/fixture_key in light_refs.Copy()) // copy - resolve_fixture() prunes the source as it goes
		var/obj/machinery/light/fixture = resolve_fixture(fixture_key)
		if(!fixture)
			continue
		var/list/settings = light_settings[fixture_key]
		var/list/coordinates = splittext(fixture_key, ",")
		fixtures += list(list(
			"key" = fixture_key,
			"name" = fixture.name,
			"x" = text2num(coordinates[1]),
			"y" = text2num(coordinates[2]),
			"on" = settings?["on"] != FALSE,
			"color" = settings?["color"] || initial(fixture.bulb_colour),
			"custom_color" = !isnull(settings?["color"]),
			"level" = settings?["level"] || 0,
			// The fixture's live values, so the readout describes the lamp rather than the save file.
			"range" = fixture.brightness,
			"power" = fixture.bulb_power,
			"working" = fixture.status == LIGHT_OK,
		))
	return fixtures

#undef APARTMENT_GAS_STANDARD
#undef APARTMENT_GAS_NITROGEN
#undef APARTMENT_GAS_PLASMA
#undef APARTMENT_ENV_BREAKER
#undef APARTMENT_ENV_GAS_PRESET
#undef APARTMENT_ENV_TEMPERATURE
#undef APARTMENT_ENV_LIGHTS
