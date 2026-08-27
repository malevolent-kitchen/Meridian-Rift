/// Owns physical/registry concerns for district apartment blocks - which districts, block instances, and units
/// exist, and who owns what. Never touches apartment contents/save-load logic (that's SSapartments' job).
///
/// A district has no shell/hallway map of its own - it's a dedicated stack of z-levels, one per storey
/// (setup_district_zlevels()), that block instances get placed onto as separate, spaced-apart "island" buildings.
SUBSYSTEM_DEF(districts)
	name = "Districts"
	init_stage = INITSTAGE_LAST
	// Polls every 5s purely to drive the empty-district unload timer - everything else here is event-driven.
	wait = 5 SECONDS
	dependencies = list(
		/datum/controller/subsystem/mapping,
		/datum/controller/subsystem/apartments,
	)

	/// district_id -> the one /datum/district_definition instance discovered for it at boot.
	var/list/district_definitions = list()
	/// district_id -> /datum/district
	var/list/districts = list()
	/// block_instance_id -> /datum/district_block_instance
	var/list/block_instances = list()
	/// "[ckey]::[slot_index]" -> /datum/district_slot
	var/list/slots_by_owner = list()
	/// district_id -> (building_number -> /datum/district_block_instance). Unit numbers restart at 1 inside each
	/// building, so a unit is only addressable as (district, building, unit).
	var/list/blocks_by_building_number = list()
	/// district_id -> /datum/json_database backing data/apartment_districts/[district_id].json.
	var/list/district_registries = list()
	/// district_id -> count of block instances spawned so far, for deterministic block_instance_id naming. Doubles
	/// as the building-number counter, since block ids are minted append-only from it.
	var/list/next_overflow_index = list()

/datum/controller/subsystem/districts/Initialize()
	for(var/definition_type in subtypesof(/datum/district_definition))
		var/datum/district_definition/definition = new definition_type()
		if(!definition.district_id)
			continue

		district_definitions[definition.district_id] = definition

		var/datum/district/new_district = new
		new_district.district_id = definition.district_id
		new_district.display_name = definition.display_name
		districts[definition.district_id] = new_district

		district_registries[definition.district_id] = new /datum/json_database("data/apartment_districts/[definition.district_id].json")
		blocks_by_building_number[definition.district_id] = list()
		// Seeded from the ledger's own block count, not 0 - block IDs are append-only, so this is always the true
		// high-water mark regardless of whether every recorded block actually replays successfully this boot.
		next_overflow_index[definition.district_id] = length(district_registries[definition.district_id].get_key("blocks") || list())

		validate_district_interior_footprints(definition)

		if(!setup_district_zlevels(definition))
			continue

		// Replay first (reconciliation needs every recorded slot to exist), then reconcile ownership, then seed -
		// seeding before reconciliation would see every replayed unit as vacant and never top up after a restart.
		replay_blocks(definition.district_id)
		reconcile_district_ledger(definition.district_id)
		seed_district(definition.district_id)

		// Blocks have to be built once regardless - registration is a physical scan. Keep the first
		// preload_block_count of them standing as this district's pinned founding blocks; revert the rest.
		pin_founding_blocks(definition)
	return SS_INIT_SUCCESS

/// Creates a district's own dedicated z-levels - one per storey, ground floor first. Only the ground floor is
/// reservation-enabled; the floors above it are the same x/y directly overhead, linked by ZTRAIT_UP/ZTRAIT_DOWN so
/// stairs, falling and openspace transparency behave as they do anywhere else. No shell/hallway map, and no
/// region-wide sky painting above the ground floor - each block paints its own footprint via paint_block_sky().
/datum/controller/subsystem/districts/proc/setup_district_zlevels(datum/district_definition/definition)
	var/datum/district/district = districts[definition.district_id]
	var/floors = max(definition.floor_count, 1)
	for(var/floor_index in 1 to floors)
		var/list/traits = list(
			// Openspace above the ground floor, so an upper storey drops through instead of resting on solid sky.
			ZTRAIT_BASETURF = (floor_index == 1) ? definition.sky_turf_type : definition.open_sky_turf_type,
			ZTRAIT_NOPARALLAX = TRUE,
			ZTRAIT_DISTRICT_SKY = definition.parallax_layer_type,
			ZTRAIT_GRAVITY = TRUE,
		)
		if(floor_index == 1)
			traits[ZTRAIT_RESERVED] = TRUE
		if(floor_index > 1)
			traits[ZTRAIT_DOWN] = TRUE
		if(floor_index < floors)
			traits[ZTRAIT_UP] = TRUE
		// contain_turfs = TRUE is what makes manage_z_level() populate /area/space's turfs_by_zlevel[z] for this z -
		// without it, a block's later change_area() queues into a list that was never grown to reach this index.
		var/datum/space_level/level = SSmapping.add_new_zlevel(
			floors > 1 ? "[definition.display_name] F[floor_index]" : definition.display_name,
			traits,
			contain_turfs = TRUE,
		)
		if(!level)
			log_game("District '[definition.district_id]' failed to allocate z-level [floor_index]/[floors].")
			return FALSE
		// update_plane_tracking() walks a stack via z_list[z - 1], so a gap here would silently mislink the floors.
		if(floor_index > 1 && level.z_value != district.z_values[floor_index - 1] + 1)
			log_game("District '[definition.district_id]' z-levels came out non-contiguous - district skipped.")
			return FALSE
		district.z_values += level.z_value

	district.z_value = district.z_values[1]
	SSmapping.initialize_reserved_level(district.z_value)

	// Move the ground floor's reservable region off /area/space (NO_GRAVITY) onto one shared /area/misc/condo
	// instance - each block's own template load still overwrites its own footprint with its own area on top. Upper
	// floors are covered per block by register_block_instance(); nothing outside a building is reachable up there.
	district.field_area = new /area/misc/condo
	var/x1 = SHUTTLE_TRANSIT_BORDER
	var/y1 = SHUTTLE_TRANSIT_BORDER
	var/x2 = world.maxx - SHUTTLE_TRANSIT_BORDER
	var/y2 = world.maxy - SHUTTLE_TRANSIT_BORDER
	for(var/turf/current_turf as anything in block(locate(x1, y1, district.z_value), locate(x2, y2, district.z_value)))
		var/area/current_area = get_area(current_turf)
		if(current_area != district.field_area)
			current_turf.change_area(current_area, district.field_area)
		CHECK_TICK

	log_game("District '[definition.district_id]' ready on z-level(s) [jointext(district.z_values, ", ")].")
	return TRUE

/// Boot-time warning if a district's interior template is bigger than the room its front doors open onto. Lives
/// here rather than in SSapartments because the ceiling is per-room_type and therefore a district property, and
/// SSapartments initializes before any district definition exists.
/datum/controller/subsystem/districts/proc/validate_district_interior_footprints(datum/district_definition/definition)
	for(var/room_type in definition.interior_template_keys_by_room_type)
		var/datum/map_template/condo/current_template = definition.interior_templates_by_room_type[room_type]
		if(!current_template)
			stack_trace("District '[definition.district_id]' room_type '[room_type]' maps to '[definition.interior_template_keys_by_room_type[room_type]]', which isn't a registered condo template.")
			continue
		var/list/max_size = definition.resolve_interior_max_size(room_type)
		if(current_template.width > max_size[1] || current_template.height > max_size[2])
			stack_trace("District '[definition.district_id]' room_type '[room_type]' template '[current_template.name]' is [current_template.width]x[current_template.height], exceeding its [max_size[1]]x[max_size[2]] ceiling.")

/// A block's reservation footprint extended across every floor of its district's z-stack. Only the ground floor is
/// reserved, so reservation.reserved_turfs alone never covers the storeys above it. Cached - a block's footprint is
/// fixed for the life of the round.
/datum/controller/subsystem/districts/proc/get_block_footprint_turfs(datum/district_block_instance/instance)
	if(instance.footprint_turfs)
		return instance.footprint_turfs
	var/turf/bottom_left = instance.reservation?.bottom_left_turfs?[1]
	var/turf/top_right = instance.reservation?.top_right_turfs?[1]
	if(!bottom_left || !top_right)
		return list()
	instance.footprint_turfs = block(
		bottom_left.x, bottom_left.y, bottom_left.z,
		top_right.x, top_right.y, get_district_top_z(instance.district_id) || bottom_left.z,
	)
	return instance.footprint_turfs

/// The z of a district's topmost floor, or null if it has none yet.
/datum/controller/subsystem/districts/proc/get_district_top_z(district_id)
	var/list/z_values = districts[district_id]?.z_values
	return length(z_values) ? z_values[length(z_values)] : null

/// Paints a block instance's footprint - every floor of it - to the district's solid sky turf, filling the
/// DISTRICT_BLOCK_MARGIN ring around the building on each storey so an upper-floor window looks out onto sky rather
/// than black. Delta-only, so once painted it converts nothing on a reload.
/datum/controller/subsystem/districts/proc/paint_block_sky(district_id, datum/district_block_instance/instance)
	var/datum/district_definition/definition = district_definitions[district_id]
	if(!definition || !instance?.reservation)
		return

	condo_bulk_convert_turfs(get_block_footprint_turfs(instance), definition.sky_turf_type)

/// Physically (re)loads one block instance onto its already-reserved footprint and (re)registers its slots.
/// Idempotent. Shared by spawn_block_instance()/replay_blocks() and ensure_district_loaded().
/datum/controller/subsystem/districts/proc/load_block_instance(datum/district_block_instance/instance)
	if(instance.is_loading)
		UNTIL(!instance.is_loading)
		return instance.is_loaded
	if(instance.is_loaded)
		return TRUE
	var/turf/bottom_left = instance.reservation.bottom_left_turfs[1]
	if(!bottom_left)
		return FALSE

	instance.is_loading = TRUE
	paint_block_sky(instance.district_id, instance)
	activate_reservation_atmos(instance.reservation)
	var/turf/anchor = locate(
		bottom_left.x + DISTRICT_BLOCK_MARGIN,
		bottom_left.y + DISTRICT_BLOCK_MARGIN,
		bottom_left.z,
	)
	if(!validate_block_depth(instance, anchor))
		instance.is_loading = FALSE
		return FALSE
	// map_template.load()'s own atmos border prepass only covers the anchor's own z. Without this the storeys above
	// it reach ChangeTurf() with live adjacency and flood the log with process_cell() runtimes.
	condo_atmos_prepass(block(
		max(1, anchor.x - 1), max(1, anchor.y - 1), anchor.z,
		min(world.maxx, anchor.x + instance.block_template.width),
		min(world.maxy, anchor.y + instance.block_template.height),
		anchor.z + instance.block_template.depth - 1,
	))
	// skip_same_type is safe here because unload_block_instance() cleared every turf's contents and left the shell
	// standing - an unchanged tile has nothing to reconstruct, and reconstructing it is most of what a reload costs.
	var/list/bounds = load_condo_template(instance.block_template, anchor, skip_same_type = TRUE)
	if(!bounds)
		instance.is_loading = FALSE
		return FALSE
	condo_rederive_baseturfs(block(bounds[MAP_MINX], bounds[MAP_MINY], bounds[MAP_MINZ], bounds[MAP_MAXX], bounds[MAP_MAXY], bounds[MAP_MAXZ]))
	register_block_instance(instance, bounds)
	instance.is_loaded = TRUE
	instance.is_loading = FALSE
	return TRUE

/// Whether the district's z-stack is tall enough for this block's template. Without this check, parsed_map's
/// crop_map path calls raw world.incrementMaxZ() and desynchronises world.maxz from SSmapping.z_list.
/datum/controller/subsystem/districts/proc/validate_block_depth(datum/district_block_instance/instance, turf/anchor)
	var/top_z = get_district_top_z(instance.district_id) || anchor.z
	if(anchor.z + instance.block_template.depth - 1 <= top_z)
		return TRUE
	log_game("District block '[instance.block_instance_id]' template '[instance.block_template.name]' is [instance.block_template.depth] floor(s) tall, taller than district '[instance.district_id]' - refusing to load.")
	return FALSE

/// Reservation turfs are born atmos-isolated (initialize_reserved_level() sets blocks_air), and until the pool
/// pre-paint landed it was the full ChangeTurf inside turf.empty() that happened to clear it. Now that those hit
/// the same-type fast path, clearing it is this pass's job - plain var writes instead of a region-wide conversion.
/datum/controller/subsystem/districts/proc/activate_reservation_atmos(datum/turf_reservation/reservation)
	for(var/turf/reserved_turf as anything in reservation.reserved_turfs)
		if(!reserved_turf.blocks_air)
			continue
		reserved_turf.blocks_air = FALSE
		CALCULATE_ADJACENT_TURFS(reserved_turf, NORMAL_TURF)

/// Tears down one block instance's physical content and reverts its reservation to bare district sky. Saves and
/// clears every slot first, then force-clears every turf's contents. The turf shell is deliberately left standing:
/// repainting it to sky only to have the next load stamp the identical types back is the single largest source of
/// churn in this system, and leaving it means that reload skips those turfs entirely. Never releases the
/// reservation or touches slot ownership/numbering.
/datum/controller/subsystem/districts/proc/unload_block_instance(datum/district_block_instance/instance)
	if(instance.is_loading)
		UNTIL(!instance.is_loading)
	for(var/local_index in instance.slots)
		var/datum/district_slot/slot = instance.slots[local_index]
		SSapartments.save_and_clear_slot_for_district_unload(slot)
		slot.front_door = null

	for(var/turf/current_turf as anything in get_block_footprint_turfs(instance))
		for(var/mob/living/occupant in current_turf)
			// Shouldn't normally happen (this only runs once confirmed empty, or during boot) - defends against a
			// last-instant race rather than letting turf.empty() below force-qdel() a living mob.
			occupant.forceMove(SSapartments.get_return_location(occupant) || find_safe_turf())
			to_chat(occupant, span_warning("The space around you shifts violently, shoving you out of the way!"))
		// empty() allocates two filtered contents lists even for a bare turf, and most of a reservation is bare.
		if(length(current_turf.contents))
			current_turf.empty(null)
		CHECK_TICK

	instance.is_loaded = FALSE

/// Clears every unpinned block instance in a district. Pinned (preloaded) blocks stay built for the whole round.
/datum/controller/subsystem/districts/proc/unload_district_blocks(district_id)
	var/datum/district/district = districts[district_id]
	if(!district)
		return
	district.is_unloading = TRUE
	var/block_count = 0
	var/slot_count = 0
	var/pinned_count = 0
	for(var/block_instance_id in district.block_instance_ids)
		var/datum/district_block_instance/instance = block_instances[block_instance_id]
		if(!instance)
			continue
		if(instance.is_pinned)
			pinned_count++
			continue
		slot_count += length(instance.slots)
		unload_block_instance(instance)
		block_count++
	district.is_loaded = FALSE
	district.is_unloading = FALSE
	log_game("District '[district_id]' unloaded ([block_count] block(s), [slot_count] slot(s)), [pinned_count] pinned block(s) kept.")

/// Keeps this district's first preload_block_count blocks standing as pinned founding blocks and reverts the rest.
/// Runs once, at the end of the district's own boot pass.
/datum/controller/subsystem/districts/proc/pin_founding_blocks(datum/district_definition/definition)
	var/datum/district/district = districts[definition.district_id]
	var/pinned = 0
	district.is_unloading = TRUE
	for(var/block_instance_id in district.block_instance_ids)
		var/datum/district_block_instance/instance = block_instances[block_instance_id]
		if(!instance)
			continue
		if(pinned < definition.preload_block_count)
			instance.is_pinned = TRUE
			pinned++
			continue
		unload_block_instance(instance)
	district.is_loaded = FALSE
	district.is_unloading = FALSE
	log_game("District '[definition.district_id]' pinned [pinned]/[definition.preload_block_count] founding block(s) at boot.")

/// Whether an empty-district unload has anything left to reclaim here.
/datum/controller/subsystem/districts/proc/has_unpinned_loaded_blocks(datum/district/district)
	for(var/block_instance_id in district.block_instance_ids)
		var/datum/district_block_instance/instance = block_instances[block_instance_id]
		if(instance && instance.is_loaded && !instance.is_pinned)
			return TRUE
	return FALSE

/// Background, one chunk per tick: converts still-unused pool turfs on a district z to that district's sky. This
/// is the one conversion nothing can avoid (the turfs really are /turf/open/space/basic), so it's done here, off
/// the interactive path, rather than 2500 at a time inside whichever reservation happens to need them. Once a
/// region is painted, _reserve_area()'s turf.empty() hits ChangeTurf()'s same-type fast path forever after.
/// Returns TRUE if it did work this tick.
/datum/controller/subsystem/districts/proc/run_pool_prepaint()
	for(var/district_id in districts)
		var/datum/district/district = districts[district_id]
		if(district.pool_paint_done || !district.z_value)
			continue
		// Never mutate turfs out from under an in-flight block load/unload.
		if(district.is_loading || district.is_unloading)
			continue
		var/datum/district_definition/definition = district_definitions[district_id]
		var/region_width = world.maxx - SHUTTLE_TRANSIT_BORDER * 2 + 1
		var/region_height = world.maxy - SHUTTLE_TRANSIT_BORDER * 2 + 1
		var/region_size = region_width * region_height

		var/list/chunk = list()
		var/scanned = 0
		while(district.pool_paint_cursor < region_size && scanned < DISTRICT_POOL_PAINT_CHUNK)
			var/cursor = district.pool_paint_cursor
			district.pool_paint_cursor++
			scanned++
			var/turf/candidate = locate(
				SHUTTLE_TRANSIT_BORDER + (cursor % region_width),
				SHUTTLE_TRANSIT_BORDER + round(cursor / region_width),
				district.z_value,
			)
			// Only ever touch turfs nothing has reserved - a reserved footprint may have a loaded block standing on it.
			if(candidate && (candidate.turf_flags & UNUSED_RESERVATION_TURF))
				chunk += candidate

		if(length(chunk))
			// Synchronous on purpose: yielding mid-chunk would let a reservation claim these turfs underneath us.
			condo_bulk_convert_turfs(chunk, definition.sky_turf_type, KILL_EXCITED, allow_yield = FALSE)
			// The replacement turf took its type's default, but an unclaimed pool turf must stay atmos-isolated.
			for(var/turf/pool_turf as anything in chunk)
				if(pool_turf.turf_flags & UNUSED_RESERVATION_TURF)
					pool_turf.blocks_air = TRUE

		if(district.pool_paint_cursor >= region_size)
			district.pool_paint_done = TRUE
			log_game("District '[district_id]' finished pre-painting its reservation pool to sky.")
		return TRUE
	return FALSE

/// Background, one block per tick: builds this district up to preload_block_count pinned founding blocks. A
/// "go home" arriving before this finishes just takes the ordinary on-demand path.
/datum/controller/subsystem/districts/proc/run_block_preload()
	for(var/district_id in districts)
		var/datum/district_definition/definition = district_definitions[district_id]
		var/datum/district/district = districts[district_id]
		if(!definition.preload_block_count || !district.z_value)
			continue
		// A block build is ~12s of background work - it must never compete with a player-triggered load, which is
		// exactly what "go home" does. Yield the district back to them and resume once they've left.
		if(district.is_loading || district.is_unloading || is_district_occupied(district_id))
			continue
		var/pinned = 0
		for(var/block_instance_id in district.block_instance_ids)
			var/datum/district_block_instance/instance = block_instances[block_instance_id]
			if(instance?.is_pinned)
				pinned++
		if(pinned >= definition.preload_block_count)
			continue
		var/datum/district_block_instance/fresh = spawn_block_instance(district_id)
		if(!fresh)
			continue
		fresh.is_pinned = TRUE
		log_game("District '[district_id]' preloaded pinned block '[fresh.block_instance_id]' ([pinned + 1]/[definition.preload_block_count]).")
		return TRUE
	return FALSE

/// Ensures every block in a district is physically loaded - idempotent. A slot's door only physically exists once
/// its district is loaded; a door-open trigger can only reach an already-loaded district in the first place, so
/// genuine first-loads only arrive via the PDA/relocation queue. Individual block load failures aren't fatal.
/datum/controller/subsystem/districts/proc/ensure_district_loaded(district_id)
	var/datum/district/district = districts[district_id]
	if(!district)
		return FALSE
	if(district.is_unloading)
		UNTIL(!district.is_unloading)
	if(district.is_loading)
		UNTIL(!district.is_loading)
	if(district.is_loaded)
		return TRUE
	district.is_loading = TRUE

	cancel_pending_district_unload(district_id, "district loading")

	for(var/block_instance_id in district.block_instance_ids)
		var/datum/district_block_instance/instance = block_instances[block_instance_id]
		if(!instance)
			continue
		if(!load_block_instance(instance))
			log_game("District '[district_id]' failed to reload block '[block_instance_id]'.")

	district.is_loaded = TRUE
	district.is_loading = FALSE
	return TRUE

/// Whether any minded living mob is currently anywhere on district_id's own z-level - deliberately whole-z-level,
/// so hallways/common areas count as presence too. Used for the single-district re-verify right before an unload
/// actually fires; fire() does its own batched equivalent rather than calling this once per district.
/datum/controller/subsystem/districts/proc/is_district_occupied(district_id)
	var/datum/district/district = districts[district_id]
	if(!district)
		return FALSE
	for(var/mob/living/living_mob as anything in GLOB.mob_living_list)
		if(living_mob.mind && (living_mob.z in district.z_values))
			return TRUE
	return FALSE

/// Marks a district as newly-empty and schedules a full unload district_empty_unload_delay_seconds from now.
/datum/controller/subsystem/districts/proc/schedule_district_unload(district_id, reason)
	var/datum/district/district = districts[district_id]
	if(!district || district.pending_unload_timer_id)
		return
	district.empty_since = world.time
	district.pending_unload_timer_id = addtimer(CALLBACK(src, PROC_REF(perform_scheduled_district_unload), district_id), CONFIG_GET(number/district_empty_unload_delay_seconds) SECONDS, TIMER_STOPPABLE)
	log_game("District '[district_id]' is empty - unload scheduled in [CONFIG_GET(number/district_empty_unload_delay_seconds)]s ([reason]).")

/// Cancels a pending scheduled unload, if any. No-ops silently if nothing's pending.
/datum/controller/subsystem/districts/proc/cancel_pending_district_unload(district_id, reason)
	var/datum/district/district = districts[district_id]
	if(!district || !district.pending_unload_timer_id)
		return
	deltimer(district.pending_unload_timer_id)
	district.pending_unload_timer_id = null
	district.empty_since = null
	log_game("District '[district_id]' unload cancelled ([reason]).")

/// The actual unload, once district_empty_unload_delay_seconds has passed since first observed empty. Re-verifies
/// the district is genuinely still empty - defends against a last-instant arrival landing in the same window.
/datum/controller/subsystem/districts/proc/perform_scheduled_district_unload(district_id)
	var/datum/district/district = districts[district_id]
	if(!district)
		return
	district.pending_unload_timer_id = null
	if(district.is_loading || is_district_occupied(district_id))
		log_game("District '[district_id]' unload aborted - no longer empty.")
		district.empty_since = null
		return
	log_game("District '[district_id]' unload beginning ([world.time - district.empty_since] ticks empty).")
	unload_district_blocks(district_id)

/datum/controller/subsystem/districts/fire(resumed)
	// Both are no-ops once each district's pool is uniform and its preload quota is met.
	run_pool_prepaint()
	run_block_preload()

	var/list/loaded_districts = list()
	for(var/district_id in districts)
		var/datum/district/district = districts[district_id]
		if(district.is_loaded)
			loaded_districts += district_id
	// Nothing loaded is the common case (every district empty) - don't walk the mob list at all for it.
	if(!length(loaded_districts))
		return

	// Otherwise one pass covers every district, rather than is_district_occupied()'s full walk per district.
	var/list/occupied_zs = list()
	for(var/mob/living/living_mob as anything in GLOB.mob_living_list)
		if(living_mob.mind)
			occupied_zs["[living_mob.z]"] = TRUE

	for(var/district_id in loaded_districts)
		var/datum/district/district = districts[district_id]
		var/occupied = FALSE
		for(var/z_value in district.z_values)
			if(occupied_zs["[z_value]"])
				occupied = TRUE
				break
		if(occupied)
			cancel_pending_district_unload(district_id, "re-occupied")
		else if(!district.pending_unload_timer_id && has_unpinned_loaded_blocks(district))
			schedule_district_unload(district_id, "empty")

/// Boot-time inventory seeding - spawns blocks until the vacancy floor is met, so a brand new district has enough
/// vacant units to browse from round start. Runs after ledger reconciliation, so replayed-but-owned units don't
/// read as vacant inventory. The spawn counter bounds the loop against a block template that registers zero units.
/datum/controller/subsystem/districts/proc/seed_district(district_id)
	var/datum/district/district = districts[district_id]
	var/spawned = 0
	while(district.vacant_count < CONFIG_GET(number/district_vacancy_floor) && spawned < CONFIG_GET(number/max_concurrent_district_overflow_blocks))
		if(!spawn_block_instance(district_id))
			return
		spawned++

/// Replays a district's previously-spawned block instances in recorded order, recreating identical
/// block_instance_ids and unit numbering across a restart. Resolves each entry's recorded block_template by type
/// rather than picking a fresh random one, falling back to a random pick only if that template no longer exists.
/datum/controller/subsystem/districts/proc/replay_blocks(district_id)
	var/datum/json_database/registry = district_registries[district_id]
	var/datum/district_definition/definition = district_definitions[district_id]
	if(!registry || !definition || !length(definition.block_templates))
		return

	var/building_number = 0
	for(var/list/entry as anything in registry.get_key("blocks"))
		building_number++
		var/datum/map_template/district_block/chosen_template
		var/recorded_type = text2path(entry["block_template"])
		for(var/datum/map_template/district_block/candidate as anything in definition.block_templates)
			if(candidate.type == recorded_type)
				chosen_template = candidate
				break
		if(!chosen_template)
			chosen_template = pick(definition.block_templates)

		var/datum/turf_reservation/district_block/reservation = SSmapping.request_turf_block_reservation(
			chosen_template.width + DISTRICT_BLOCK_MARGIN * 2,
			chosen_template.height + DISTRICT_BLOCK_MARGIN * 2,
			1,
			z_reservation = districts[district_id].z_value,
			reservation_type = /datum/turf_reservation/district_block,
			turf_type_override = definition.sky_turf_type, // born already tinted, so the first paint is a near-no-op
		)
		if(!reservation)
			log_game("District '[district_id]' failed to replay block '[entry["block_instance_id"]]' - reservation failed.")
			continue
		reservation.block_template = chosen_template

		var/datum/district_block_instance/instance = new
		instance.block_instance_id = entry["block_instance_id"]
		instance.district_id = district_id
		// Recorded blocks are append-only, so replaying them in order reproduces the same building numbers.
		instance.building_number = building_number
		instance.block_template = chosen_template
		instance.reservation = reservation
		block_instances[instance.block_instance_id] = instance
		blocks_by_building_number[district_id]["[building_number]"] = instance
		districts[district_id].block_instance_ids += instance.block_instance_id

		if(!load_block_instance(instance))
			log_game("District '[district_id]' failed to replay block '[entry["block_instance_id"]]' - load failed.")
			block_instances -= instance.block_instance_id
			blocks_by_building_number[district_id] -= "[building_number]"
			districts[district_id].block_instance_ids -= instance.block_instance_id
			qdel(reservation)
			continue

/// Walks a district's registry for previously-claimed units and restores slots_by_owner/each slot's ownership
/// fields to match. Runs after replay_blocks() (every recorded slot must exist) and before seed_district() (which
/// reads the vacancy this restores). A unit whose recorded block/slot no longer resolves is logged and skipped,
/// not silently dropped or reissued.
/datum/controller/subsystem/districts/proc/reconcile_district_ledger(district_id)
	var/datum/json_database/registry = district_registries[district_id]
	if(!registry)
		return
	var/list/units = registry.get_key("units")
	for(var/block_key in units)
		var/datum/district_block_instance/instance = block_instances[block_key]
		var/list/block_units = units[block_key]
		for(var/unit_key in block_units)
			var/datum/district_slot/slot = instance?.slots?[unit_key]
			if(!slot)
				log_game("District '[district_id]' block '[block_key]' unit [unit_key] no longer resolves to a valid slot - ownership record kept on file but not reactivated this boot.")
				continue
			var/list/entry = block_units[unit_key]
			slot.owner_ckey = entry["owner_ckey"]
			slot.owner_slot_index = entry["owner_slot_index"]
			slot.owner_display_name = entry["owner_display_name"]
			slot.owner_locked = entry["owner_locked"] || FALSE
			slots_by_owner[owner_key(slot.owner_ckey, slot.owner_slot_index)] = slot
			// Bypasses claim_specific_unit() - needs the same vacant_count decrement, since register_block_instance()
			// already counted this slot as vacant earlier this boot.
			districts[district_id].vacant_count--

/// Force-saves every district registry - the normal debounced write isn't guaranteed to fire before a clean reboot exits.
/datum/controller/subsystem/districts/Shutdown()
	for(var/district_id in district_registries)
		var/datum/json_database/registry = district_registries[district_id]
		registry.save_now()

/// Returns the physical unit assigned to (ckey, slot_index), or null if they're still on the legacy
/// floating-reservation system.
/datum/controller/subsystem/districts/proc/get_slot_for_owner(ckey, slot_index)
	return slots_by_owner[owner_key(ckey, slot_index)]

/// Looks up a specific unit without claiming it. Unit numbers restart inside each building, so the building
/// number is part of the address.
/datum/controller/subsystem/districts/proc/get_slot_by_unit_number(district_id, building_number, unit_number)
	var/datum/district_block_instance/instance = blocks_by_building_number[district_id]?["[building_number]"]
	return instance?.slots?["[unit_number]"]

/// A district's units grouped by building, in building then unit order, for the Real Estate app's browser. A slot
/// whose room_type doesn't resolve shows null template fields - the mapper mistake is logged once at registration
/// time, not here (this runs on every UI poll).
/datum/controller/subsystem/districts/proc/get_district_listing(district_id)
	var/datum/district/district = districts[district_id]
	var/datum/district_definition/definition = district_definitions[district_id]
	if(!district || !definition)
		return list()
	var/list/listing = list()
	for(var/block_instance_id in district.block_instance_ids)
		var/datum/district_block_instance/instance = block_instances[block_instance_id]
		if(!instance || !length(instance.slots))
			continue
		var/list/units = list()
		for(var/local_index in instance.slots)
			var/datum/district_slot/slot = instance.slots[local_index]
			var/datum/map_template/condo/interior_template = definition.interior_templates_by_room_type[slot.room_type]
			units += list(list(
				"unit_number" = slot.unit_number,
				"floor" = slot.floor_number,
				"vacant" = isnull(slot.owner_ckey),
				"owner_display_name" = slot.owner_display_name,
				"room_type" = slot.room_type,
				"template_display_name" = interior_template?.name,
				"width" = interior_template?.width,
				"height" = interior_template?.height,
				"base_price" = interior_template?.base_price,
			))
		listing += list(list(
			"building_number" = instance.building_number,
			"display_name" = definition.building_display_name(instance.building_number),
			"units" = units,
		))
	return listing

/// Claims a specific, already-listed unit for an owner - re-validates it's still vacant server-side (never trusts
/// a possibly-stale client listing). Non-yielding throughout, so two simultaneous claims can't interleave.
/datum/controller/subsystem/districts/proc/claim_specific_unit(district_id, building_number, unit_number, ckey, owner_slot_index, display_name)
	var/datum/district_slot/slot = get_slot_by_unit_number(district_id, building_number, unit_number)
	if(!slot || slot.owner_ckey)
		return null

	slot.owner_ckey = ckey
	slot.owner_slot_index = owner_slot_index
	slot.owner_display_name = display_name
	if(slot.mailbox)
		slot.mailbox.owner_ckey = ckey
		slot.mailbox.owner_slot_index = owner_slot_index
	slots_by_owner[owner_key(ckey, owner_slot_index)] = slot
	write_unit_to_registry(slot)
	districts[district_id].vacant_count--

	maybe_top_up_district(district_id)
	return slot

/// Releases an owner's unit back to vacant - ownership only, never loadedness.
/datum/controller/subsystem/districts/proc/release_slot(ckey, owner_slot_index)
	var/key = owner_key(ckey, owner_slot_index)
	var/datum/district_slot/slot = slots_by_owner[key]
	if(!slot)
		return
	slots_by_owner -= key
	slot.owner_ckey = null
	slot.owner_slot_index = null
	slot.owner_display_name = null
	slot.owner_locked = FALSE // never carry a previous tenant's lock into the next purchase
	if(slot.mailbox)
		slot.mailbox.owner_ckey = null
		slot.mailbox.owner_slot_index = null
	write_unit_to_registry(slot)
	districts[slot.block_instance.district_id].vacant_count++

/// Builds the slots_by_owner/registry lookup key for a given ckey + character slot index.
/datum/controller/subsystem/districts/proc/owner_key(ckey, slot_index)
	if(!ckey || isnull(slot_index))
		return null
	return "[ckey]::[slot_index]"

/// Writes (or, if now vacant, removes) a unit's current ownership state into its district's registry file. Keyed
/// by block_instance_id then unit_number, since unit numbers only identify a unit within their own building.
/datum/controller/subsystem/districts/proc/write_unit_to_registry(datum/district_slot/slot)
	var/datum/json_database/registry = district_registries[slot.block_instance.district_id]
	if(!registry)
		return
	var/block_key = slot.block_instance.block_instance_id
	var/list/units = registry.get_key("units") || list()
	var/list/block_units = units[block_key] || list()
	if(slot.owner_ckey)
		block_units["[slot.unit_number]"] = list(
			"owner_ckey" = slot.owner_ckey,
			"owner_slot_index" = slot.owner_slot_index,
			"owner_display_name" = slot.owner_display_name,
			"owner_locked" = slot.owner_locked,
		)
	else
		block_units -= "[slot.unit_number]"
	if(length(block_units))
		units[block_key] = block_units
	else
		units -= block_key
	registry.set_key("units", units)

/// Post-claim top-up (not a pre-claim gate, which would let a claim yield mid-transaction) - if a district's
/// vacancy just dropped below the configured floor, spawn one more block so browsing never runs dry.
/datum/controller/subsystem/districts/proc/maybe_top_up_district(district_id)
	var/datum/district/district = districts[district_id]
	if(district.vacant_count >= CONFIG_GET(number/district_vacancy_floor))
		return
	var/datum/district_block_instance/instance = spawn_block_instance(district_id)
	// A block spawned while the district is currently unloaded should stay consistent - built once, then torn back down.
	if(instance && !district.is_loaded)
		unload_block_instance(instance)

/// Deterministic "reading order" for /front_door instances within one block - ground floor up, then north (higher
/// y) first, then west (lower x) first for two on the same row. This assigns each unit its number within its own
/// building, not any per-door variable, so a building's top-floor penthouses always number last.
/proc/cmp_district_front_door_reading_order(obj/machinery/door/airlock/district_slot/front_door/a, obj/machinery/door/airlock/district_slot/front_door/b)
	if(a.z != b.z)
		return a.z - b.z
	if(a.y != b.y)
		return b.y - a.y
	return a.x - b.x

/// Labels every turf in `allowed_turfs` with its nearest front door by walkable path - one multi-source
/// breadth-first flood-fill seeded from every front door at once, rather than one fill per thing looking for its
/// door. Walkability is turf density only (a closed door is a dense *object* on an open floor turf, so door tiles
/// stay traversable), so a door on the far side of a wall from a physically-closer front door can never match to
/// it. A dense turf is labeled but never expanded through - something mounted on a wall still resolves to the
/// unit that wall belongs to, without letting anything path through it. Returns turf -> front door; a turf absent
/// from the result is unreachable from every front door.
/proc/build_nearest_front_door_map(list/front_doors, list/allowed_turfs)
	var/list/nearest_by_turf = list()
	var/list/queue = list()
	// Seeded in reading order (the caller sorts front_doors first), so equidistant ties resolve deterministically.
	for(var/obj/machinery/door/airlock/district_slot/front_door/candidate as anything in front_doors)
		var/turf/door_turf = get_turf(candidate)
		if(!door_turf || nearest_by_turf[door_turf])
			continue
		nearest_by_turf[door_turf] = candidate
		queue += door_turf

	var/queue_index = 1
	while(queue_index <= length(queue))
		var/turf/current = queue[queue_index]
		queue_index++
		var/obj/machinery/door/airlock/district_slot/front_door/claiming_door = nearest_by_turf[current]
		for(var/direction in GLOB.cardinals)
			var/turf/neighbor = get_step(current, direction)
			if(!neighbor || nearest_by_turf[neighbor])
				continue
			if(allowed_turfs && !allowed_turfs[neighbor])
				continue
			nearest_by_turf[neighbor] = claiming_door
			if(!neighbor.density)
				queue += neighbor
	return nearest_by_turf

/// Scans `bounds` for every district_slot door, builds (on first sight) or re-attaches to (on a district reload)
/// one /datum/district_slot per front_door found. Purely positional - front doors sort into reading order and get
/// sequential local positions; every secondary/balcony door and mailbox matches to whichever front door in the
/// same block is physically nearest by walkable path.
///
/// Each genuinely-new slot mints a permanent unit_number once and never again - reproducible across restarts since
/// replay_blocks() always processes blocks in the same append-only order and doors always sort the same way.
/// Editing an *earlier* block's front-door count between restarts shifts every later block's displayed numbers -
/// accepted tradeoff for zero persisted numbering state, since ownership itself keys off block_instance_id + slot_index.
///
/// Also registers the block's footprint for live placement-cap enforcement, once ever.
/datum/controller/subsystem/districts/proc/register_block_instance(datum/district_block_instance/instance, list/bounds)
	var/list/scan_turfs = block(bounds[MAP_MINX], bounds[MAP_MINY], bounds[MAP_MINZ], bounds[MAP_MAXX], bounds[MAP_MAXY], bounds[MAP_MAXZ])

	// Extends the block's own area across the entire reservation (margin included) - a purchased interior can be
	// wider/taller than the block's own pre-drawn room. Without this an overflowing edge lands on still-/area/space
	// turf with no owner_ckey/owning_slot, crashing link_owned_apartment_turfs().
	var/area/misc/condo/block_area = get_area(scan_turfs[1])
	if(istype(block_area) && instance.reservation)
		for(var/turf/reserved_turf as anything in get_block_footprint_turfs(instance))
			var/area/current_area = get_area(reserved_turf)
			if(current_area != block_area)
				reserved_turf.change_area(current_area, block_area)

	// One pass over the block's contents, collecting everything registration cares about - machinery has no
	// self-registering global list the way landmarks do. Marker qdels are deferred past the loop so removing one
	// can't shift a turf's contents list under the iteration and skip the door sharing its tile.
	var/list/front_doors = list()
	var/list/secondary_doors = list()
	var/list/mailboxes = list()
	var/list/rotation_dir_by_turf = list()
	var/list/mirrored_turfs = list()
	var/list/consumed_markers = list()
	var/list/scan_turf_lookup = list() // bounds the flood-fill below to this block's own footprint
	for(var/turf/current_turf as anything in scan_turfs)
		scan_turf_lookup[current_turf] = TRUE
		for(var/atom/movable/found as anything in current_turf)
			if(istype(found, /obj/machinery/door/airlock/district_slot))
				if(istype(found, /obj/machinery/door/airlock/district_slot/front_door))
					front_doors += found
				else
					secondary_doors += found
			else if(istype(found, /obj/structure/apartment_mailbox))
				mailboxes += found
			else if(istype(found, /obj/effect/landmark/district_unit_rotation))
				rotation_dir_by_turf[current_turf] = found.dir
				consumed_markers += found
			else if(istype(found, /obj/effect/landmark/district_unit_mirror))
				mirrored_turfs[current_turf] = TRUE
				consumed_markers += found
	for(var/obj/effect/landmark/marker as anything in consumed_markers)
		qdel(marker)

	sortTim(front_doors, GLOBAL_PROC_REF(cmp_district_front_door_reading_order))
	if(!length(front_doors))
		log_game("District block '[instance.block_instance_id]' has no district_slot/front_door placed - registered 0 units.")

	// One shared flood-fill labels every walkable turf with its nearest front door - each secondary door and
	// mailbox then matches with a single lookup.
	var/list/nearest_front_door_by_turf = build_nearest_front_door_map(front_doors, scan_turf_lookup)

	// front_door -> list of every secondary door matched to it.
	var/list/secondary_doors_by_front_door = list()
	for(var/obj/machinery/door/airlock/district_slot/secondary as anything in secondary_doors)
		var/obj/machinery/door/airlock/district_slot/front_door/nearest = nearest_front_door_by_turf[get_turf(secondary)]
		if(!nearest)
			log_game("District block '[instance.block_instance_id]' has a secondary door with no front_door reachable in the same block - left unresolved (won't load anything when opened).")
			continue
		LAZYADD(secondary_doors_by_front_door[nearest], secondary)

	// front_door -> its one matched mailbox.
	var/list/mailbox_by_front_door = list()
	for(var/obj/structure/apartment_mailbox/mailbox_instance as anything in mailboxes)
		var/obj/machinery/door/airlock/district_slot/front_door/nearest = nearest_front_door_by_turf[get_turf(mailbox_instance)]
		if(!nearest)
			log_game("District block '[instance.block_instance_id]' has a mailbox with no front_door reachable in the same block - left unresolved.")
			continue
		if(mailbox_by_front_door[nearest])
			log_game("District block '[instance.block_instance_id]' has more than one mailbox matched to the same front door - keeping the first, ignoring the rest.")
			continue
		mailbox_by_front_door[nearest] = mailbox_instance

	var/district_id = instance.district_id
	var/datum/district_definition/definition = district_definitions[district_id]
	var/list/z_values = districts[district_id].z_values

	var/local_index = 0
	for(var/obj/machinery/door/airlock/district_slot/front_door/chosen_door as anything in front_doors)
		local_index++
		var/datum/district_slot/slot = instance.slots["[local_index]"]
		if(!slot)
			slot = new
			slot.block_instance = instance
			// Numbering is local to this building and purely positional, so it needs no persisted state and never
			// shifts when some other building is added, removed or reordered.
			slot.slot_index = local_index
			slot.unit_number = local_index
			instance.slots["[local_index]"] = slot

			districts[district_id].total_units++
			districts[district_id].vacant_count++ // every new slot starts vacant

		slot.front_door = chosen_door
		// entrance_dir/mirrored come from the rotation/mirror markers co-located on this door's own turf, not from
		// the door itself - no marker means SOUTH/unmirrored.
		var/turf/door_turf = get_turf(chosen_door)
		slot.floor_number = max(1, z_values.Find(door_turf.z))
		slot.entrance_dir = rotation_dir_by_turf[door_turf] || SOUTH
		slot.mirrored = !!mirrored_turfs[door_turf]
		slot.room_type = chosen_door.room_type
		// Validated here rather than in get_district_listing(), which runs on every UI poll.
		if(!definition.interior_templates_by_room_type[slot.room_type])
			log_game("District '[district_id]' Unit [slot.unit_number] front door has room_type '[slot.room_type]' with no matching interior template in its district definition - it can't be purchased until one is added.")
		chosen_door.resolved_slot = slot
		chosen_door.name = "unit [slot.unit_number] front door"
		for(var/obj/machinery/door/airlock/district_slot/secondary as anything in secondary_doors_by_front_door[chosen_door])
			secondary.resolved_slot = slot
			secondary.name = "unit [slot.unit_number] airlock"

		// The mailbox is permanent block architecture, not respawned per-load - re-wired here on every
		// registration, stamped with whatever ownership this slot already has.
		slot.mailbox = mailbox_by_front_door[chosen_door]
		if(slot.mailbox)
			slot.mailbox.name = "unit [slot.unit_number] mailbox"
			slot.mailbox.owner_ckey = slot.owner_ckey
			slot.mailbox.owner_slot_index = slot.owner_slot_index

	if(!instance.cap_signals_registered)
		// Whole block, not per-slot - handle_condo_cap_arrival() resolves the specific area/slot itself.
		SSapartments.register_condo_cap_signals(scan_turfs)
		instance.cap_signals_registered = TRUE

/// The only way a block instance is created - reserves a footprint padded DISTRICT_BLOCK_MARGIN tiles on every
/// side, then loads a template picked at random from the district's block_templates onto it. Called by both
/// seed_district() (boot) and maybe_top_up_district() (ongoing growth).
/datum/controller/subsystem/districts/proc/spawn_block_instance(district_id)
	var/datum/district_definition/definition = district_definitions[district_id]
	if(!definition || !length(definition.block_templates))
		return null
	if(length(block_instances) >= CONFIG_GET(number/max_concurrent_district_overflow_blocks))
		return null

	var/datum/map_template/district_block/chosen_template = pick(definition.block_templates)
	var/datum/turf_reservation/district_block/reservation = SSmapping.request_turf_block_reservation(
		chosen_template.width + DISTRICT_BLOCK_MARGIN * 2,
		chosen_template.height + DISTRICT_BLOCK_MARGIN * 2,
		1,
		z_reservation = districts[district_id].z_value,
		reservation_type = /datum/turf_reservation/district_block,
		turf_type_override = definition.sky_turf_type, // born already tinted, so the first paint is a near-no-op
	)
	if(!reservation)
		return null
	reservation.block_template = chosen_template

	next_overflow_index[district_id]++
	var/building_number = next_overflow_index[district_id]
	var/block_instance_id = "[district_id]_[building_number]"

	var/datum/district_block_instance/instance = new
	instance.block_instance_id = block_instance_id
	instance.district_id = district_id
	instance.building_number = building_number
	instance.block_template = chosen_template
	instance.reservation = reservation
	block_instances[block_instance_id] = instance
	blocks_by_building_number[district_id]["[building_number]"] = instance
	districts[district_id].block_instance_ids += block_instance_id

	// Recorded purely so replay_blocks() can recreate this block on the next boot.
	var/datum/json_database/registry = district_registries[district_id]
	if(registry)
		var/list/blocks = registry.get_key("blocks") || list()
		blocks += list(list(
			"block_instance_id" = block_instance_id,
			"block_template" = "[chosen_template.type]",
		))
		registry.set_key("blocks", blocks)

	if(!load_block_instance(instance))
		block_instances -= block_instance_id
		blocks_by_building_number[district_id] -= "[building_number]"
		districts[district_id].block_instance_ids -= block_instance_id
		qdel(reservation)
		return null

	return instance
