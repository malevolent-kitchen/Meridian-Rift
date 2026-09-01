/// Swatches the panel offers before falling through to the client's own colour picker.
GLOBAL_LIST_INIT(apartment_panel_swatches, list(
	LIGHT_COLOR_DEFAULT,
	LIGHT_COLOR_BRIGHT_YELLOW,
	LIGHT_COLOR_ORANGE,
	LIGHT_COLOR_PINK,
	LIGHT_COLOR_PURPLE,
	LIGHT_COLOR_BLUE,
	LIGHT_COLOR_CYAN,
	LIGHT_COLOR_GREEN,
))

/// The wall panel an apartment's owner runs their unit from - lighting, circuit breaker and climate. Mapped
/// into an interior template, never spawned; it holds no state of its own, reading and writing the
/// /datum/apartment_environment on its own area, so several panels in one unit stay in sync for free.
/obj/structure/apartment_panel
	name = "environment panel"
	desc = "A wall-mounted control panel for a residential unit's lighting, power and air."
	icon = 'icons/obj/machines/wallmounts.dmi'
	icon_state = "req_comp_off"
	anchored = TRUE
	density = FALSE
	resistance_flags = INDESTRUCTIBLE | LAVA_PROOF | FIRE_PROOF | UNACIDABLE | ACID_PROOF

MAPPING_DIRECTIONAL_HELPERS(/obj/structure/apartment_panel, 30)

/obj/structure/apartment_panel/Initialize(mapload)
	. = ..()
	if(mapload)
		find_and_mount_on_atom()

/obj/structure/apartment_panel/proc/get_environment()
	var/area/misc/condo/unit_area = get_area(src)
	return istype(unit_area) ? unit_area.environment : null

/// Owner-only, matching this unit's mailbox and door lock - an unlocked door doesn't imply the run of
/// somebody else's breaker.
/obj/structure/apartment_panel/proc/can_access_panel(mob/user)
	var/area/misc/condo/unit_area = get_area(src)
	return is_apartment_owner(user, unit_area)

#ifdef TESTING
/// Server-derived debug context. Browser parameters never participate in owner, slot, container, or generation.
/obj/structure/apartment_panel/proc/resolve_debug_unload_context(mob/user)
	var/area/misc/condo/unit_area = get_area(src)
	if(!is_apartment_owner(user, unit_area))
		return null
	var/key = SSapartments.owner_key(unit_area.owner_ckey, unit_area.owner_slot_index)
	var/container = key ? SSapartments.active_owned_apartments[key] : null
	if(!container || container != (unit_area.owning_slot || unit_area.reservation))
		return null
	if(!(get_turf(src) in SSapartments.get_apartment_turfs(container)))
		return null
	var/datum/apartment_save_state/save_state = SSapartments.resolve_current_apartment_save_state(key)
	if(!save_state || save_state.container_ref?.resolve() != container)
		return null
	if(!SSapartments.validate_apartment_unload_authority(unit_area.owner_ckey, unit_area.owner_slot_index, container))
		return null
	return list(
		"owner_ckey" = unit_area.owner_ckey,
		"owner_slot_index" = unit_area.owner_slot_index,
		"container" = container,
		"generation" = save_state.load_generation,
	)
#endif

/obj/structure/apartment_panel/attack_hand(mob/user, list/modifiers)
	. = ..()
	if(.)
		return
	if(!can_access_panel(user))
		to_chat(user, span_warning("[src] rejects your identity."))
		return
	ui_interact(user)

/obj/structure/apartment_panel/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "ApartmentPanel", name)
		ui.open()

/obj/structure/apartment_panel/ui_static_data(mob/user)
	var/list/data = list()
	data["min_temperature"] = APARTMENT_CLIMATE_MIN_TEMP
	data["max_temperature"] = APARTMENT_CLIMATE_MAX_TEMP
	data["temperature_step"] = APARTMENT_CLIMATE_TEMP_STEP
	data["light_levels"] = APARTMENT_LIGHT_LEVELS
	data["swatches"] = GLOB.apartment_panel_swatches
	data["gas_presets"] = assoc_to_keys(GLOB.apartment_gas_presets)
	return data

/obj/structure/apartment_panel/ui_data(mob/user)
	var/list/data = list()
	var/datum/apartment_environment/environment = get_environment()
	// Re-checked on every poll, not just at the gates above - ownership can change while the UI stays open.
	data["authorized"] = can_access_panel(user)
	data["linked"] = !isnull(environment)
#ifdef TESTING
	data["debug_unload_available"] = !isnull(resolve_debug_unload_context(user))
#endif
	if(!environment || !data["authorized"])
		return data

	data["breaker_on"] = environment.breaker_on
	data["lights_on"] = !!environment.unit_area?.lightswitch
	data["fixtures"] = environment.fixtures_ui_data()
	data["gas_preset"] = environment.pending_gas_preset
	data["temperature"] = environment.pending_temperature
	data["climate_pending"] = environment.climate_pending()
	data["seal_breaches"] = environment.seal_breaches()
	data["climate_active"] = !isnull(environment.climate_timer_id)
	data["climate_progress"] = environment.climate_step_index / APARTMENT_CLIMATE_STEPS
	return data

/obj/structure/apartment_panel/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	var/mob/user = ui.user
	if(!can_access_panel(user))
		return
#ifdef TESTING
	if(action == "debug_unload")
		var/list/context = resolve_debug_unload_context(user)
		if(!context)
			return
		return SSapartments.save_and_unload_loaded_apartment(
			context["owner_ckey"],
			context["owner_slot_index"],
			"testing_panel_debug_unload",
			context["container"],
			context["generation"],
		)
#endif
	var/datum/apartment_environment/environment = get_environment()
	if(!environment)
		return

	switch(action)
		if("toggle_breaker")
			environment.set_breaker(!environment.breaker_on)
			playsound(src, 'sound/machines/terminal/terminal_on.ogg', 40, TRUE)
			return TRUE

		if("toggle_lights")
			environment.set_lights_master(!environment.unit_area?.lightswitch)
			return TRUE

		if("resync")
			environment.rebuild_fixture_cache()
			return TRUE

		if("set_fixtures")
			var/list/changes = list()
			if(params["set_on"])
				changes["on"] = !!params["on"]
			if(params["set_color"])
				changes["color"] = condo_sanitize_lamp_color(params["color"]) || null
			if(params["set_level"])
				changes["level"] = text2num(params["level"])
			if(!length(changes))
				return
			for(var/fixture_key in resolve_requested_keys(params["keys"]))
				environment.update_fixture(fixture_key, changes)
			return TRUE

		if("pick_color")
			var/list/requested_keys = resolve_requested_keys(params["keys"])
			if(!length(requested_keys))
				return
			var/picked = tgui_color_picker(user, "Pick a light colour", "Light Colour", condo_sanitize_lamp_color(params["color"]) || LIGHT_COLOR_DEFAULT)
			if(!picked)
				return
			// The blocking picker means everything checked above may have moved on.
			if(!can_access_panel(user))
				return
			environment = get_environment()
			if(!environment)
				return
			for(var/fixture_key in requested_keys)
				environment.update_fixture(fixture_key, list("color" = condo_sanitize_lamp_color(picked) || null))
			return TRUE

		if("set_gas")
			environment.set_gas_preset(params["preset"])
			return TRUE

		if("set_temperature")
			environment.set_temperature(text2num(params["temperature"]))
			return TRUE

		if("commit_climate")
			if(!environment.breaker_on)
				balloon_alert(user, "no power")
				return
			environment.begin_climate_cycle()
			if(!environment.preset_is_breathable())
				visible_message(span_warning("[src] chimes an atmospheric composition warning."))
			playsound(src, 'sound/machines/terminal/terminal_prompt.ogg', 40, TRUE)
			return TRUE

/// The client's requested fixture list, reduced to plain strings. The keys themselves are only ever used as
/// a lookup into the cache, so an unrecognised one simply resolves to nothing.
/obj/structure/apartment_panel/proc/resolve_requested_keys(requested)
	var/list/resolved = list()
	if(istext(requested))
		return list(requested)
	if(!islist(requested))
		return resolved
	for(var/fixture_key in requested)
		if(istext(fixture_key))
			resolved += fixture_key
	return resolved
