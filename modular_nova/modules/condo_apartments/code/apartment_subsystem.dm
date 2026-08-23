#define CONDO_APARTMENT_DATA_FORMAT_VERSION 1
#define APARTMENT_IDLE_SWEEP_INTERVAL (2 MINUTES)

SUBSYSTEM_DEF(apartments)
	name = "Apartments"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_KEEP_TIMING
	wait = 5 SECONDS
	dependencies = list(
		/datum/controller/subsystem/condos,
		/datum/controller/subsystem/persistence,
	)

	/// Per-owner JSON-backed registries, one per ckey with an apartment. Lazily created via get_ckey_registry().
	var/list/ckey_registries = list()

	/// "[ckey]::[slot_index]" -> currently-loaded apartment container - either a /datum/turf_reservation/condo
	/// (legacy) or a /datum/district_slot (district). resolve_apartment_bounds() tells the two apart.
	var/list/active_owned_apartments = list()

	/// "[ckey]::[slot_index]" -> TRUE while a legacy reservation load is mid-flight for that key - reentrancy
	/// guard mirroring /datum/district_slot's own is_loading.
	var/list/reservations_loading = list()

	/// FIFO queue of pending post-spawn relocations. See apartment_relocation_queue.dm.
	var/list/relocation_queue = list()

	/// world.time gate so the AFK idle-sweep only runs every APARTMENT_IDLE_SWEEP_INTERVAL, despite fire() itself
	/// running every 5s to keep the relocation queue responsive.
	var/next_idle_sweep = 0

	/// WEAKREF(mob) -> turf they were standing on immediately before being moved into an apartment, so the exit
	/// prompt can send them back where they actually came from.
	var/list/return_locations = list()

	/// owner_key -> list of /obj items sitting in that owner's lost & found (CONDO_APARTMENT_OBJECT_CAP overflow).
	/// In-memory only, never written to the JSON registry.
	var/list/lost_and_found = list()

	/// TRUE only while handle_condo_cap_arrival() is itself moving a rejected item - its own forceMove() lands
	/// somewhere with the same signals registered (another full apartment, in the worst case), and letting that
	/// arrival process would recurse until the stack blew.
	var/cap_bounce_in_progress = FALSE

/datum/controller/subsystem/apartments/Initialize()
	validate_purchasable_template_footprints()
	validate_district_interior_footprints()
	resolve_district_interior_entrance_offsets()
	return SS_INIT_SUCCESS

/// Defensive boot-time warning (not a hard failure) if a purchasable template exceeds the configured footprint cap.
/datum/controller/subsystem/apartments/proc/validate_purchasable_template_footprints()
	var/max_tiles = CONFIG_GET(number/max_purchasable_apartment_tiles)
	for(var/template_name in SScondos.condo_templates)
		var/datum/map_template/condo/current_template = SScondos.condo_templates[template_name]
		if(!current_template.purchasable)
			continue
		if((current_template.width * current_template.height) > max_tiles)
			stack_trace("Purchasable condo template '[template_name]' is [current_template.width]x[current_template.height] ([current_template.width * current_template.height] tiles), exceeding the configured max_purchasable_apartment_tiles ([max_tiles]).")

/// Sibling of validate_purchasable_template_footprints() for district_interior templates - has to fit the fixed
/// 15x15 slot it'll be centered into.
/datum/controller/subsystem/apartments/proc/validate_district_interior_footprints()
	for(var/template_name in SScondos.condo_templates)
		var/datum/map_template/condo/current_template = SScondos.condo_templates[template_name]
		if(!current_template.district_interior)
			continue
		if(current_template.width > DISTRICT_INTERIOR_MAX_WIDTH || current_template.height > DISTRICT_INTERIOR_MAX_HEIGHT)
			stack_trace("District interior template '[template_name]' is [current_template.width]x[current_template.height], exceeding DISTRICT_INTERIOR_MAX_WIDTH/HEIGHT ([DISTRICT_INTERIOR_MAX_WIDTH]x[DISTRICT_INTERIOR_MAX_HEIGHT]).")

/// Resolves each district_interior template's landing_zone_x/y_offset from its own apartment_entrance marker, if
/// it has one - overwrites any hand-authored value. A template with no marker keeps its hand-authored offsets.
/datum/controller/subsystem/apartments/proc/resolve_district_interior_entrance_offsets()
	var/marker_type = /obj/effect/landmark/apartment_entrance
	for(var/template_name in SScondos.condo_templates)
		var/datum/map_template/condo/current_template = SScondos.condo_templates[template_name]
		if(!current_template.district_interior)
			continue

		var/already_cached = current_template.cached_map
		if(!already_cached)
			current_template.preload_size(current_template.mappath, TRUE)
		if(!current_template.cached_map)
			log_game("District interior template '[template_name]' failed to parse for entrance-marker resolution.")
			continue

		var/marker_present = FALSE
		for(var/key in current_template.cached_map.grid_models)
			if(findtext(current_template.cached_map.grid_models[key], "[marker_type]"))
				marker_present = TRUE
				break

		if(!marker_present)
			log_game("District interior template '[template_name]' has no apartment_entrance marker placed yet - falling back to its hand-authored landing_zone_x_offset/y_offset.")
		else
			var/list/offset = current_template.discover_offset(marker_type)
			var/discovered_x = offset[1] - 1
			var/discovered_y = offset[2] - 1
			var/x_mismatch = !isnull(current_template.landing_zone_x_offset) && current_template.landing_zone_x_offset != discovered_x
			var/y_mismatch = !isnull(current_template.landing_zone_y_offset) && current_template.landing_zone_y_offset != discovered_y
			if(x_mismatch || y_mismatch)
				stack_trace("District interior template '[template_name]' has both a hand-authored landing_zone_x_offset/y_offset AND an apartment_entrance marker at a different position - the marker wins; remove the hand-authored offset.")
			current_template.landing_zone_x_offset = discovered_x
			current_template.landing_zone_y_offset = discovered_y

		if(!already_cached && !current_template.keep_cached_map)
			current_template.cached_map = null

/datum/controller/subsystem/apartments/fire(resumed)
	process_relocation_queue()
	if(world.time >= next_idle_sweep)
		next_idle_sweep = world.time + APARTMENT_IDLE_SWEEP_INTERVAL
		run_idle_sweep()

/// Force-saves every currently-loaded apartment on a clean reboot, regardless of occupancy or client state.
/// Reservations are deliberately not released - the world is about to fully restart.
/datum/controller/subsystem/apartments/Shutdown()
	for(var/key in active_owned_apartments)
		var/container = active_owned_apartments[key]
		var/list/bounds = resolve_apartment_bounds(container)
		var/turf/bottom_left = bounds?["bottom_left"]
		var/area/misc/condo/current_area = bottom_left ? get_area(bottom_left) : null
		if(!istype(current_area) || isnull(current_area.owner_ckey))
			continue
		snapshot_and_save_apartment(current_area.owner_ckey, current_area.owner_slot_index, container)
	// The saves above only queue debounced writes - force them to disk now.
	for(var/ckey in ckey_registries)
		var/datum/json_database/player_registry = ckey_registries[ckey]
		player_registry.save_now()

/// Returns the (lazily created, cached) per-ckey registry for the given ckey, or null if ckey is empty.
/datum/controller/subsystem/apartments/proc/get_ckey_registry(ckey)
	if(!ckey)
		return null
	if(ckey_registries[ckey])
		return ckey_registries[ckey]
	var/datum/json_database/player_registry = new("data/player_saves/[ckey[1]]/[ckey]/condo_apartments.json")
	if(isnull(player_registry.get_key("schema_version")))
		player_registry.set_key("schema_version", CONDO_APARTMENT_DATA_FORMAT_VERSION)
	ckey_registries[ckey] = player_registry
	return player_registry

/// Builds the active_owned_apartments lookup key for a given ckey + character slot index.
/datum/controller/subsystem/apartments/proc/owner_key(ckey, slot_index)
	if(!ckey || isnull(slot_index))
		return null
	return "[ckey]::[slot_index]"

/// Immediately reclaims whatever's currently loaded for (ckey, slot_index), with no save step. Must run before
/// the caller clears ownership - both unload paths key off the still-live ownership fields.
/datum/controller/subsystem/apartments/proc/force_unload_apartment(ckey, slot_index)
	var/datum/district_slot/assigned_slot = SSdistricts.get_slot_for_owner(ckey, slot_index)
	if(assigned_slot)
		unload_slot_apartment(assigned_slot)
		return
	if(active_owned_apartments[owner_key(ckey, slot_index)])
		release_apartment_reservation(ckey, slot_index)

/// Returns the raw record list for a given owner's apartment, or null if they don't have one.
/datum/controller/subsystem/apartments/proc/get_apartment_record(ckey, slot_index)
	var/datum/json_database/player_registry = get_ckey_registry(ckey)
	if(!player_registry || isnull(slot_index))
		return null
	return player_registry.get_key("[slot_index]")

/// Writes (creates or replaces) the record for a given owner's apartment and queues a debounced disk save.
/datum/controller/subsystem/apartments/proc/save_apartment_record(ckey, slot_index, list/record)
	var/datum/json_database/player_registry = get_ckey_registry(ckey)
	if(!player_registry || isnull(slot_index))
		return
	player_registry.set_key("[slot_index]", record)

/// Wipes an apartment's record outright - used when an apartment is sold back. No preserved "repurchase" slot.
/datum/controller/subsystem/apartments/proc/delete_apartment_record(ckey, slot_index)
	var/datum/json_database/player_registry = get_ckey_registry(ckey)
	if(!player_registry || isnull(slot_index))
		return
	player_registry.remove("[slot_index]")

/// Records where a mob was standing right before being moved into an apartment. Always overwrites.
/datum/controller/subsystem/apartments/proc/remember_return_location(mob/user, turf/from)
	if(!from)
		return
	return_locations[WEAKREF(user)] = from

/// Returns the remembered pre-entry turf for a mob, or null if none is recorded.
/datum/controller/subsystem/apartments/proc/get_return_location(mob/user)
	var/turf/remembered = return_locations[WEAKREF(user)]
	return istype(remembered) ? remembered : null

/// Clears a mob's remembered return location - called once it's actually been used to leave.
/datum/controller/subsystem/apartments/proc/clear_return_location(mob/user)
	return_locations -= WEAKREF(user)

/// Parks `thing` in the given owner's lost & found if there's room. Returns FALSE without moving anything if full.
/datum/controller/subsystem/apartments/proc/stash_lost_item(ckey, slot_index, obj/thing)
	var/key = owner_key(ckey, slot_index)
	if(!key || QDELETED(thing))
		return FALSE
	if(length(lost_and_found[key]) >= CONDO_LOST_AND_FOUND_CAP)
		return FALSE
	thing.moveToNullspace()
	LAZYADD(lost_and_found[key], thing)
	return TRUE

/// Wipes a given owner's lost & found outright, qdel()ing whatever's still parked in it.
/datum/controller/subsystem/apartments/proc/clear_lost_and_found(ckey, slot_index)
	var/key = owner_key(ckey, slot_index)
	if(!key)
		return
	for(var/obj/thing as anything in lost_and_found[key])
		qdel(thing)
	lost_and_found -= key

#undef APARTMENT_IDLE_SWEEP_INTERVAL
#undef CONDO_APARTMENT_DATA_FORMAT_VERSION
