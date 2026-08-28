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
	/// block_instance_ids whose margin ring still needs painting to district sky, drained by run_block_sky_paint().
	var/list/pending_sky_paint = list()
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

		// Replay first, then reconcile ownership - reconciliation needs every recorded slot to already exist.
		// Nothing is *seeded* here: building a district's first block costs 3-12s each, and run_block_preload()
		// already does that work a block per tick in the background. A district that boots with an empty ledger
		// therefore comes up with no inventory and fills in over the first few fires.
		replay_blocks(definition.district_id)
		reconcile_district_ledger(definition.district_id)

		// Replayed blocks had to be built to be registered - registration is a physical scan. Keep the first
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

	// Move the ground floor off /area/space (NO_GRAVITY) onto one shared /area/misc/condo instance - each block's own
	// template load still overwrites its own footprint with its own area on top. Upper floors are covered per block
	// by register_block_instance(); nothing outside a building is reachable up there. Ordered before
	// initialize_reserved_level() deliberately: that runs SSatoms.InitializeAtoms() over the whole level, and with
	// the area already switched /turf/open/space/Initialize() paints each turf's own starlight overlay itself -
	// which is precisely the work transfer_area_lighting() would otherwise redo one turf at a time afterwards.
	district.field_area = new /area/misc/condo
	claim_zlevel_for_area(district.z_value, district.field_area)
	SSmapping.initialize_reserved_level(district.z_value)

	log_game("District '[definition.district_id]' ready on z-level(s) [jointext(district.z_values, ", ")].")
	return TRUE

/// Moves every turf on `z_value` off the world's default area and onto `target_area` in one pass - the map loader's
/// own bulk idiom (reader.dm), not one change_area() per turf across the ~50k turfs a district z-level holds.
/// Only valid on a freshly created z-level whose turfs are all still in the default area: it hands that area's whole
/// per-z list over rather than filtering it, which is also what keeps anything from landing in
/// turfs_to_uncontain_by_zlevel for SSarea_contents to grind back down one `-=` at a time.
/datum/controller/subsystem/districts/proc/claim_zlevel_for_area(z_value, area/target_area)
	var/area/global_area = GLOB.areas_by_type[world.area]
	LISTASSERTLEN(global_area.turfs_by_zlevel, z_value, list())
	var/list/level_turfs = global_area.turfs_by_zlevel[z_value]
	if(!length(level_turfs))
		level_turfs = Z_TURFS(z_value)
	LISTASSERTLEN(target_area.turfs_by_zlevel, z_value, list())
	target_area.turfs_by_zlevel[z_value] = level_turfs
	global_area.turfs_by_zlevel[z_value] = list()
	target_area.contents += level_turfs
	target_area.reg_in_areas_in_z()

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

/// The part of a block's footprint paint_block_sky() actually has to convert: everything except the region the block
/// template is about to stamp over regardless. That leaves the DISTRICT_BLOCK_MARGIN ring on every storey, which is
/// the whole point of the paint - an upper-floor window looking out onto sky rather than black. Painting the interior
/// first and then immediately stamping the template on top of it is the largest piece of dead work in a block load:
/// 5,772 turfs on a four-storey block, of which 4,329 are raw space taking a real ChangeTurf before being overwritten.
/// Safe because no block template uses template_noop, so a first load stamps every tile inside its own bounds.
/// Cached alongside footprint_turfs - a block's geometry is fixed for the life of the round.
/datum/controller/subsystem/districts/proc/get_block_sky_paint_turfs(datum/district_block_instance/instance)
	if(instance.sky_paint_turfs)
		return instance.sky_paint_turfs
	var/turf/bottom_left = instance.reservation?.bottom_left_turfs?[1]
	if(!bottom_left)
		return list()
	var/stamp_min_x = bottom_left.x + DISTRICT_BLOCK_MARGIN
	var/stamp_min_y = bottom_left.y + DISTRICT_BLOCK_MARGIN
	var/stamp_max_x = stamp_min_x + instance.block_template.width - 1
	var/stamp_max_y = stamp_min_y + instance.block_template.height - 1
	var/stamp_max_z = bottom_left.z + instance.block_template.depth - 1
	var/list/ring = list()
	for(var/turf/candidate as anything in get_block_footprint_turfs(instance))
		if(candidate.z <= stamp_max_z && ISINRANGE(candidate.x, stamp_min_x, stamp_max_x) && ISINRANGE(candidate.y, stamp_min_y, stamp_max_y))
			continue
		ring += candidate
	instance.sky_paint_turfs = ring
	return ring

/// Paints the margin ring around a block instance - every floor of it - to the district's solid sky turf, so an
/// upper-floor window looks out onto sky rather than black. Delta-only, so once painted it converts nothing on a
/// reload. Returns how many turfs it actually converted.
/datum/controller/subsystem/districts/proc/paint_block_sky(district_id, datum/district_block_instance/instance)
	var/datum/district_definition/definition = district_definitions[district_id]
	if(!definition || !instance?.reservation)
		return 0

	return condo_bulk_convert_turfs(get_block_sky_paint_turfs(instance), definition.sky_turf_type)

/// Initializes the turfs this block reaches on the floors above the ground.
///
/// add_new_zlevel() initializes nothing and only the ground floor gets initialize_reserved_level(), so the storeys
/// above it are raw /turf/open/space/basic - whose New() returns early, so they never reach Initialize() and never
/// get an air mixture. A block perimeter that ends up atmos-adjacent to one drives process_cell() straight into
/// "Cannot execute null.archive()", every tick, for the rest of the round.
///
/// Scoped to this block rather than the whole z-level: adjacency only ever forms with a neighbour, so the footprint
/// plus one tile is the entire reach of a loaded block. That is ~8,100 turfs against ~195,000 for initializing every
/// floor of a four-storey district outright. The void beyond stays uninitialized and so renders black rather than as
/// lit space - nothing can reach it, and run_pool_prepaint() only ever paints the ground floor anyway.
/datum/controller/subsystem/districts/proc/initialize_block_upper_floors(datum/district_block_instance/instance)
	var/turf/bottom_left = instance.reservation?.bottom_left_turfs?[1]
	var/turf/top_right = instance.reservation?.top_right_turfs?[1]
	if(!bottom_left || !top_right)
		return
	var/top_z = get_district_top_z(instance.district_id) || bottom_left.z
	if(top_z <= bottom_left.z)
		return
	// InitializeAtoms() paces itself and skips anything already INITIALIZED_1, so overlapping block rings are free.
	SSatoms.InitializeAtoms(block(
		max(1, bottom_left.x - 1), max(1, bottom_left.y - 1), bottom_left.z + 1,
		min(world.maxx, top_right.x + 1), min(world.maxy, top_right.y + 1), top_z,
	))

/// Background, one chunk per tick: paints queued block margin rings to their district's sky.
///
/// Purely cosmetic, so it has no business on the boot path where it was 6s of a 45s init. It is also where that cost
/// came from: ChangeTurf() runs an enable_starlight() sweep over the neighbours of every turf converted away from
/// space, which over a contiguous 3,168-turf ring is almost entirely redundant. Deferring sidesteps that rather than
/// touching core lighting. Returns TRUE if it did work this tick.
/datum/controller/subsystem/districts/proc/run_block_sky_paint()
	while(length(pending_sky_paint))
		var/block_instance_id = pending_sky_paint[1]
		var/datum/district_block_instance/instance = block_instances[block_instance_id]
		if(!instance)
			pending_sky_paint.Cut(1, 2)
			continue
		var/datum/district/district = districts[instance.district_id]
		// Never mutate turfs out from under an in-flight load or unload - try again next tick.
		if(instance.is_loading || district?.is_loading || district?.is_unloading)
			return FALSE

		var/datum/district_definition/definition = district_definitions[instance.district_id]
		var/list/ring = get_block_sky_paint_turfs(instance)
		var/list/chunk = list()
		while(instance.sky_paint_cursor < length(ring) && length(chunk) < DISTRICT_POOL_PAINT_CHUNK)
			instance.sky_paint_cursor++
			var/turf/candidate = ring[instance.sky_paint_cursor]
			if(candidate && CONDO_TURF_NEEDS_CONVERT(candidate, definition.sky_turf_type))
				chunk += candidate

		if(length(chunk))
			// Synchronous on purpose, same as the pool pre-paint: yielding mid-chunk would let a load mutate these.
			condo_bulk_convert_turfs(chunk, definition.sky_turf_type, NORMAL_TURF, allow_yield = FALSE)

		if(instance.sky_paint_cursor >= length(ring))
			pending_sky_paint.Cut(1, 2)
		return TRUE
	return FALSE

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

	var/turf/anchor = locate(
		bottom_left.x + DISTRICT_BLOCK_MARGIN,
		bottom_left.y + DISTRICT_BLOCK_MARGIN,
		bottom_left.z,
	)
	if(!validate_block_depth(instance, anchor))
		return FALSE

	instance.is_loading = TRUE
	var/start_time = REALTIMEOFDAY

	if(!instance.upper_floors_initialized)
		initialize_block_upper_floors(instance)
		instance.upper_floors_initialized = TRUE
	// The margin ring is cosmetic - it's what an upper-floor window looks out onto - so it goes on the background
	// queue rather than the boot path. See run_block_sky_paint().
	var/queued_sky = length(get_block_sky_paint_turfs(instance))
	if(queued_sky)
		instance.sky_paint_cursor = 0
		pending_sky_paint |= instance.block_instance_id
	activate_reservation_atmos(instance.reservation)
	var/paint_time = REALTIMEOFDAY

	// map_template.load()'s own atmos border prepass only covers the anchor's own z. Without this the storeys above
	// it reach ChangeTurf() with live adjacency and flood the log with process_cell() runtimes.
	condo_atmos_prepass(block(
		max(1, anchor.x - 1), max(1, anchor.y - 1), anchor.z,
		min(world.maxx, anchor.x + instance.block_template.width),
		min(world.maxy, anchor.y + instance.block_template.height),
		anchor.z + instance.block_template.depth - 1,
	))
	var/atmos_time = REALTIMEOFDAY

	// skip_same_type is safe here because unload_block_instance() cleared every turf's contents and left the shell
	// standing - an unchanged tile has nothing to reconstruct, and reconstructing it is most of what a reload costs.
	var/list/created_atoms = list()
	var/list/bounds = load_condo_template(instance.block_template, anchor, skip_same_type = TRUE, created_atoms = created_atoms)
	if(!bounds)
		instance.is_loading = FALSE
		return FALSE
	var/template_time = REALTIMEOFDAY

	// One region for all three consumers below - block() over the same 5,772 turfs was being allocated three separate
	// times per load (here, inside register_block_instance(), and again by initTemplateBounds() upstream).
	var/list/block_turfs = block(bounds[MAP_MINX], bounds[MAP_MINY], bounds[MAP_MINZ], bounds[MAP_MAXX], bounds[MAP_MAXY], bounds[MAP_MAXZ])
	condo_rederive_baseturfs(block_turfs)
	// Belt and braces on lighting: the template's own ChangeTurf and initTemplateBounds() both build these, but a
	// block coming up flat-bright means something in that chain missed, and the count tells us where.
	condo_repair_missing_lighting(block_turfs, "block '[instance.block_instance_id]'")
	var/baseturf_time = REALTIMEOFDAY

	register_block_instance(instance, bounds, block_turfs, created_atoms)
	instance.is_loaded = TRUE
	instance.is_loading = FALSE

	// One line per block, deliberately kept: nothing else in the game profiles this window (SSinit_profiler runs
	// before SSdistricts and clears the profiler on its way out), and without it a regression here is only visible
	// as arithmetic on log timestamps.
	log_game("District block '[instance.block_instance_id]' loaded in [(REALTIMEOFDAY - start_time) / 10]s \
		(sky [(paint_time - start_time) / 10]s/[queued_sky] queued, atmos [(atmos_time - paint_time) / 10]s, \
		template [(template_time - atmos_time) / 10]s, baseturfs [(baseturf_time - template_time) / 10]s, \
		register [(REALTIMEOFDAY - baseturf_time) / 10]s).")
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
		// fill_inset left the interior as RESERVED_TURF_TYPE for the template to overwrite. Those turfs never ran
		// Initialize() and have no air mixture, so un-isolating one here - before the template has replaced it -
		// is what process_cell()'s "Cannot execute null.archive()" looks like. The template's own turfs come up
		// air-connected by type, so the interior needs nothing from this pass.
		if(istype(reserved_turf, /turf/open/space/basic))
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
///
/// Every district advances each tick rather than one district running to completion before the next one starts, and
/// the chunk budget counts turfs actually *converted* - a probe that lands on an already-sky or currently-reserved
/// turf costs a locate() and a flag read, not a ChangeTurf(), so spending the tick's whole budget on those just made
/// the walk take hundreds of extra ticks to reach real work. DISTRICT_POOL_PAINT_CHUNK stays the knob for the
/// per-tick conversion spend; the probe cap only bounds the scan itself.
/// Returns TRUE if it did work this tick.
/datum/controller/subsystem/districts/proc/run_pool_prepaint()
	var/did_work = FALSE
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
		var/probed = 0
		while(district.pool_paint_cursor < region_size && length(chunk) < DISTRICT_POOL_PAINT_CHUNK && probed < DISTRICT_POOL_PAINT_PROBE_CAP)
			var/cursor = district.pool_paint_cursor
			district.pool_paint_cursor++
			probed++
			var/turf/candidate = locate(
				SHUTTLE_TRANSIT_BORDER + (cursor % region_width),
				SHUTTLE_TRANSIT_BORDER + round(cursor / region_width),
				district.z_value,
			)
			// Only ever touch turfs nothing has reserved - a reserved footprint may have a loaded block standing on it.
			if(candidate && (candidate.turf_flags & UNUSED_RESERVATION_TURF) && CONDO_TURF_NEEDS_CONVERT(candidate, definition.sky_turf_type))
				chunk += candidate

		if(length(chunk))
			did_work = TRUE
			// Synchronous on purpose: yielding mid-chunk would let a reservation claim these turfs underneath us.
			condo_bulk_convert_turfs(chunk, definition.sky_turf_type, KILL_EXCITED, allow_yield = FALSE)
			// The replacement turf took its type's default, but an unclaimed pool turf must stay atmos-isolated.
			for(var/turf/pool_turf as anything in chunk)
				if(pool_turf.turf_flags & UNUSED_RESERVATION_TURF)
					pool_turf.blocks_air = TRUE

		if(district.pool_paint_cursor >= region_size)
			district.pool_paint_done = TRUE
			log_game("District '[district_id]' finished pre-painting its reservation pool to sky.")
	return did_work

/// Background, one block per tick: builds this district up to preload_block_count pinned founding blocks. A
/// "go home" arriving before this finishes just takes the ordinary on-demand path.
/datum/controller/subsystem/districts/proc/run_block_preload()
	for(var/district_id in districts)
		var/datum/district_definition/definition = district_definitions[district_id]
		var/datum/district/district = districts[district_id]
		if(!district.z_value)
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
		var/needs_pinned = pinned < definition.preload_block_count
		// Inventory seeding, which used to run synchronously inside Initialize() - a district with no
		// preload_block_count at all still has to reach the vacancy floor so browsing never starts dry.
		var/at_block_cap = length(block_instances) >= CONFIG_GET(number/max_concurrent_district_overflow_blocks)
		var/needs_vacancy = !at_block_cap && district.vacant_count < CONFIG_GET(number/district_vacancy_floor)
		if(!needs_pinned && !needs_vacancy)
			continue
		var/datum/district_block_instance/fresh = spawn_block_instance(district_id)
		if(!fresh)
			continue
		if(needs_pinned)
			fresh.is_pinned = TRUE
			log_game("District '[district_id]' preloaded pinned block '[fresh.block_instance_id]' ([pinned + 1]/[definition.preload_block_count]).")
		else
			log_game("District '[district_id]' seeded block '[fresh.block_instance_id]' to meet the vacancy floor.")
			// Same as maybe_top_up_district(): a block spawned into an unloaded district is built once, then reverted.
			if(!district.is_loaded)
				unload_block_instance(fresh)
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
	// All three are no-ops once each district's pool is uniform, its rings are painted and its preload quota is met.
	run_pool_prepaint()
	run_block_sky_paint()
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
/// fields to match. Runs after replay_blocks() (every recorded slot must exist) and before run_block_preload() tops
/// the district up (it reads the vacancy this restores). A unit whose recorded block/slot no longer resolves is
/// logged and skipped, not silently dropped or reissued.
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
///
/// `scan_turfs` is the block's own region, built once by the caller. `created_atoms` is what the template load just
/// instantiated - preferred over walking every turf's contents, since initTemplateBounds() already did exactly that
/// walk upstream to build the list it hands SSatoms.
/datum/controller/subsystem/districts/proc/register_block_instance(datum/district_block_instance/instance, list/bounds, list/scan_turfs, list/created_atoms)
	if(!scan_turfs)
		scan_turfs = block(bounds[MAP_MINX], bounds[MAP_MINY], bounds[MAP_MINZ], bounds[MAP_MAXX], bounds[MAP_MAXY], bounds[MAP_MAXZ])

	// Extends the block's own area across the entire reservation (margin included) - a purchased interior can be
	// wider/taller than the block's own pre-drawn room. Without this an overflowing edge lands on still-/area/space
	// turf with no owner_ckey/owning_slot, crashing link_owned_apartment_turfs().
	//
	// Once only: nothing ever moves these turfs back out (unload_block_instance() leaves the shell standing and
	// never touches areas), and re-walking the padded footprint - ~10k turfs for a four-storey block - on every
	// reload was pure repeat work. A turf's loc *is* its area, so read that rather than paying get_area() per turf.
	var/area/misc/condo/block_area = get_area(scan_turfs[1])
	if(!instance.area_extended && istype(block_area) && instance.reservation)
		for(var/turf/reserved_turf as anything in get_block_footprint_turfs(instance))
			var/area/current_area = reserved_turf.loc
			if(current_area != block_area)
				reserved_turf.change_area(current_area, block_area)
		instance.area_extended = TRUE

	var/list/scan_turf_lookup = list() // bounds the flood-fill below to this block's own footprint
	for(var/turf/current_turf as anything in scan_turfs)
		scan_turf_lookup[current_turf] = TRUE

	// Everything registration cares about, collected in one pass - machinery has no self-registering global list the
	// way landmarks do, so it has to be gathered. Prefer what the template load handed back: SSatoms populates that
	// with movables only (get_all_contents(), so nested items too), which is the same set walking every turf's
	// contents would find, without repeating the walk initTemplateBounds() already did upstream. Falls back to that
	// walk if the load returned nothing.
	var/list/front_doors = list()
	var/list/secondary_doors = list()
	var/list/mailboxes = list()
	var/list/rotation_dir_by_turf = list()
	var/list/mirrored_turfs = list()
	var/list/consumed_markers = list()
	var/list/transport_modules = list()
	var/list/elevator_panels = list()
	var/list/elevator_music_zones = list()

	var/list/candidates = created_atoms
	if(!length(candidates))
		candidates = list()
		for(var/turf/current_turf as anything in scan_turfs)
			candidates += current_turf.contents

	// Marker qdels are deferred past the loop so removing one can't shift a contents list under the iteration and
	// skip the door sharing its tile.
	for(var/atom/movable/found as anything in candidates)
		if(istype(found, /obj/machinery/door/airlock/district_slot))
			if(istype(found, /obj/machinery/door/airlock/district_slot/front_door))
				front_doors += found
			else
				secondary_doors += found
		else if(istype(found, /obj/structure/apartment_mailbox))
			mailboxes += found
		else if(istype(found, /obj/effect/landmark/district_unit_rotation))
			rotation_dir_by_turf[get_turf(found)] = found.dir
			consumed_markers += found
		else if(istype(found, /obj/effect/landmark/district_unit_mirror))
			mirrored_turfs[get_turf(found)] = TRUE
			consumed_markers += found
		else if(istype(found, /obj/structure/transport/linear))
			transport_modules += found
		else if(istype(found, /obj/machinery/elevator_control_panel))
			elevator_panels += found
		else if(istype(found, /obj/effect/abstract/elevator_music_zone))
			elevator_music_zones += found
	for(var/obj/effect/landmark/marker as anything in consumed_markers)
		qdel(marker)

	reid_block_transports(instance, transport_modules, elevator_panels, elevator_music_zones)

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

/// Gives this block instance's elevator a transport id of its own.
///
/// A district block is one template stamped N times, so any id the map hardcodes is shared by every copy - and a
/// transport id is meant to identify exactly one lift. megabuilding preloads two blocks, both coming up claiming the
/// map's "tram_upper_center_lift", so a panel's get_associated_lift() (which just takes the first elevator controller
/// whose id matches) can bind to the *other* building's lift, and GLOB.elevator_music keeps only whichever zone
/// registered last. Re-id here rather than in the map: no literal can be unique across instances of one template.
///
/// Runs after the load, by which point the controller already exists (a lift platform builds it in its own
/// Initialize) and has consumed and qdel'd the id landmark, so this rewrites the controller directly and re-links
/// every panel that was pointing at the shared id.
/datum/controller/subsystem/districts/proc/reid_block_transports(datum/district_block_instance/instance, list/transport_modules, list/elevator_panels, list/elevator_music_zones)
	var/list/controllers = list()
	for(var/obj/structure/transport/linear/module as anything in transport_modules)
		if(module.transport_controller_datum)
			controllers |= module.transport_controller_datum
	if(!length(controllers))
		return

	if(length(controllers) > 1)
		log_game("District block '[instance.block_instance_id]' has [length(controllers)] transport controllers - only the first is re-id'd, the rest keep the template's shared id and will collide across blocks.")

	var/datum/transport_controller/linear/controller = controllers[1]
	var/old_id = controller.specific_transport_id
	var/new_id = "[instance.block_instance_id]_lift"
	if(old_id == new_id)
		return
	controller.specific_transport_id = new_id

	for(var/obj/effect/abstract/elevator_music_zone/zone as anything in elevator_music_zones)
		if(zone.linked_elevator_id != old_id)
			continue
		if(GLOB.elevator_music[old_id] == zone)
			GLOB.elevator_music -= old_id
		zone.linked_elevator_id = new_id
		GLOB.elevator_music[new_id] = zone

	for(var/obj/machinery/elevator_control_panel/panel as anything in elevator_panels)
		if(panel.linked_elevator_id != old_id)
			continue
		panel.linked_elevator_id = new_id
		// It already linked during the template's own init, to whichever controller matched the shared id first, so
		// re-resolve against the id it should have had. Deliberately not link_with_lift(): that also re-runs
		// elevator_music_zone.link_to_panel(), whose three RegisterSignal calls pass no override and so warn once
		// each about overriding the registrations the first link already made. The panel/music signal wiring is
		// keyed on the objects, not the id, so it survives the rename untouched - only the lift needs re-resolving.
		var/datum/transport_controller/linear/relinked = panel.get_associated_lift()
		if(!relinked)
			log_game("District block '[instance.block_instance_id]' panel at [AREACOORD(panel)] found no lift for '[new_id]' after re-id.")
			continue
		panel.lift_weakref = WEAKREF(relinked)
		panel.populate_destinations_list(relinked)

/// The only way a block instance is created - reserves a footprint padded DISTRICT_BLOCK_MARGIN tiles on every
/// side, then loads a template picked at random from the district's block_templates onto it. Called by both
/// run_block_preload() (background seeding/preloading) and maybe_top_up_district() (ongoing growth).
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
