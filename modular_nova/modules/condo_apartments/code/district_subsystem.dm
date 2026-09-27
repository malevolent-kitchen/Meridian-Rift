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
	/// "[ckey]::[slot_index]" -> the exact in-flight district ownership token. Purchase claims and prepared sales
	/// share this map so no owner can cross either transaction boundary concurrently.
	var/list/claim_transitions_by_owner = list()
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

/// Removes a failed block template attempt and restores its authenticated stamp footprint to district sky. A failed
/// postcondition quarantines the district instead of reopening load/door gates around partially initialized shell.
/datum/controller/subsystem/districts/proc/cleanup_failed_district_block_load(
	datum/district_block_instance/instance,
	list/stamp_turfs,
	datum/apartment_shell_capture_window/capture_window,
	list/created_atoms,
	reason,
	datum/apartment_living_arrival_barrier/living_only/load_window,
)
	var/list/cleanup_roots = islist(created_atoms) ? created_atoms : list()
	if(load_window?.recovery_only_delete_target)
		cleanup_roots |= load_window.recovery_only_delete_target
	for(var/obj/observed as anything in capture_window?.observed_shell_objects)
		cleanup_roots |= observed
	// Acquire the exact stamp-wide authority before rolling capture ownership back or evacuating anything. From this
	// point onward, no created/observed root reaches qdel except through guarded turf.empty().
	var/datum/apartment_failed_load_cleanup_barrier/barrier = new(stamp_turfs, cleanup_roots)
	cleanup_roots = SSapartments.cleanup_failed_protected_template_load(capture_window, cleanup_roots)
	qdel(capture_window)
	var/datum/district_definition/definition = district_definitions[instance?.district_id]
	var/sky_type = definition?.sky_turf_type || instance?.reservation?.turf_type
	var/cleared = ispath(sky_type, /turf) && length(stamp_turfs) \
		&& barrier.matches_footprint(stamp_turfs) \
		&& barrier.cleanup_roots_are_contained(stamp_turfs) \
		&& barrier.cleanup_roots_are_guard_clearable() \
		&& evacuate_reservation_occupants(stamp_turfs, extra_barriers = list(barrier)) \
		&& barrier.cleanup_roots_are_contained(stamp_turfs) \
		&& barrier.seal_after_evacuation(stamp_turfs) \
		&& barrier.footprint_is_ready(stamp_turfs)
	if(cleared)
		condo_atmos_prepass(stamp_turfs)
		condo_clear_turf_self_registrations(stamp_turfs)
		for(var/turf/current as anything in stamp_turfs)
			if(!current || !barrier.is_continuation_intact(TRUE) \
				|| length(current.get_all_contents_type(/mob/living)))
				cleared = FALSE
				break
			var/x = current.x
			var/y = current.y
			var/z = current.z
			var/clear_succeeded = !!current.empty(
				sky_type,
				list(sky_type),
				flags = CHANGETURF_INHERIT_AIR | CHANGETURF_INHERIT_MOUNTS | CHANGETURF_IGNORE_APARTMENT_SHELL,
				clear_guard = barrier,
			)
			var/turf/replaced = locate(x, y, z)
			if(!clear_succeeded || !replaced || replaced.type != sky_type \
				|| !reservation_baseturfs_equal(replaced.baseturfs, list(sky_type)) \
				|| replaced.turf_flags != RESERVATION_TURF || replaced.blocks_air != TRUE \
				|| !reservation_turf_type_physics_is_canonical(replaced, sky_type) \
				|| !barrier.coordinate_has_only_expected_survivors(replaced) \
				|| !barrier.is_intact(stamp_turfs, TRUE))
				cleared = FALSE
				break
	if(cleared)
		cleared = barrier.cleanup_roots_are_deleted() \
			&& barrier.is_intact(stamp_turfs, TRUE) \
			&& barrier.retire_after_success(stamp_turfs) == TRUE
	if(!cleared)
		barrier.violation_reason ||= "failed_district_block_cleanup"
		SSapartments.retain_unresolved_living_arrival_barrier(barrier, stamp_turfs, reason)
		if(load_window)
			SSapartments.resolve_failed_apartment_load_window(load_window, stamp_turfs, FALSE, reason)
		quarantine_district_unload(districts[instance?.district_id], list(instance), APARTMENT_UNLOAD_FAILURE_PROTECTION)
		log_runtime("District block '[instance?.block_instance_id]' failed closed while cleaning a protected template load: [reason].")
		return FALSE
	qdel(barrier)
	if(!QDELETED(barrier))
		SSapartments.retain_unresolved_living_arrival_barrier(barrier, stamp_turfs, reason)
		if(load_window)
			SSapartments.resolve_failed_apartment_load_window(load_window, stamp_turfs, FALSE, reason)
		quarantine_district_unload(districts[instance?.district_id], list(instance), APARTMENT_UNLOAD_FAILURE_PROTECTION)
		return FALSE
	if(load_window && SSapartments.resolve_failed_apartment_load_window(load_window, stamp_turfs, TRUE, reason) != TRUE)
		quarantine_district_unload(districts[instance?.district_id], list(instance), APARTMENT_UNLOAD_FAILURE_PROTECTION)
		return FALSE
	return TRUE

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
	var/list/stamp_turfs = block(
		anchor.x, anchor.y, anchor.z,
		anchor.x + instance.block_template.width - 1,
		anchor.y + instance.block_template.height - 1,
		anchor.z + instance.block_template.depth - 1,
	)
	// This arrival-only window is registered before the first load-side mutation and remains active through every
	// yielding/callback-capable phase. Failure cleanup acquires its own EXCLUSIVE clear authority without releasing it.
	var/datum/apartment_living_arrival_barrier/living_only/load_window = new(stamp_turfs)
	if(load_window.load_window_is_safe(stamp_turfs) != TRUE)
		cleanup_failed_district_block_load(instance, stamp_turfs, null, list(), "initial stamp load window was not exact and empty", load_window)
		instance.is_loading = FALSE
		return FALSE

	if(!instance.upper_floors_initialized)
		initialize_block_upper_floors(instance)
		// First instruction after InitializeAtoms(), which may pace itself across ticks.
		if(load_window.load_window_is_safe(stamp_turfs) != TRUE)
			cleanup_failed_district_block_load(instance, stamp_turfs, null, list(), "living arrival detected while initializing the block stamp", load_window)
			instance.is_loading = FALSE
			return FALSE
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

	if(length(instance.apartment_shell_components))
		cleanup_failed_district_block_load(instance, stamp_turfs, null, list(), "stale block shell ownership existed before template capture", load_window)
		quarantine_district_unload(districts[instance.district_id], list(instance), APARTMENT_UNLOAD_FAILURE_PROTECTION)
		instance.is_loading = FALSE
		return FALSE
	var/datum/apartment_shell_capture_window/capture_window = SSapartments.begin_apartment_shell_capture_window(stamp_turfs)
	if(!capture_window)
		cleanup_failed_district_block_load(instance, stamp_turfs, null, list(), "block shell capture window could not be established", load_window)
		instance.is_loading = FALSE
		return FALSE
	// Unload now restores the whole block stamp to district sky. skip_same_type remains an initialization optimization
	// for an initial load whose authored turf already matches that sky coordinate.
	var/list/created_atoms = list()
	var/list/bounds = load_condo_template(
		instance.block_template,
		anchor,
		skip_same_type = TRUE,
		created_atoms = created_atoms,
		trusted_apartment_turf_change = TRUE,
	)
	// First instruction after the yielding loader. Raw loc writes bypass every movement hook, so do not inspect or
	// consume bounds/capture output before this complete recursive scan.
	if(load_window.load_window_is_safe(stamp_turfs) != TRUE)
		cleanup_failed_district_block_load(instance, stamp_turfs, capture_window, created_atoms, "living arrival detected during yielding template load", load_window)
		instance.is_loading = FALSE
		return FALSE
	if(!bounds)
		cleanup_failed_district_block_load(instance, stamp_turfs, capture_window, created_atoms, "template load returned no bounds", load_window)
		instance.is_loading = FALSE
		return FALSE
	var/template_time = REALTIMEOFDAY

	// One region for all three consumers below - block() over the same 5,772 turfs was being allocated three separate
	// times per load (here, inside register_block_instance(), and again by initTemplateBounds() upstream).
	var/list/block_turfs = block(bounds[MAP_MINX], bounds[MAP_MINY], bounds[MAP_MINZ], bounds[MAP_MAXX], bounds[MAP_MAXY], bounds[MAP_MAXZ])
	if(!apartment_same_turf_footprint(stamp_turfs, block_turfs))
		cleanup_failed_district_block_load(instance, stamp_turfs, capture_window, created_atoms, "template bounds escaped the authenticated stamp footprint", load_window)
		instance.is_loading = FALSE
		return FALSE
	var/list/captured_shell_components = capture_window.finish(created_atoms)
	// First instruction after the capture transaction: do not inspect or publish its output until raw-loc arrivals
	// have been ruled out across the complete stamp. On a committed capture, explicitly drop transferred protection
	// before the same EXCLUSIVE failure owner clears the physical roots.
	if(load_window.load_window_is_safe(stamp_turfs) != TRUE)
		if(!isnull(captured_shell_components))
			SSapartments.detach_apartment_shell_component_list(captured_shell_components)
			qdel(capture_window)
		cleanup_failed_district_block_load(
			instance,
			stamp_turfs,
			isnull(captured_shell_components) ? capture_window : null,
			created_atoms,
			"living arrival detected while finalizing block shell capture",
			load_window,
		)
		instance.is_loading = FALSE
		return FALSE
	if(isnull(captured_shell_components))
		cleanup_failed_district_block_load(instance, stamp_turfs, capture_window, created_atoms, "capture window could not authenticate every initialized shell object", load_window)
		instance.is_loading = FALSE
		return FALSE
	qdel(capture_window)
	instance.apartment_shell_components = captured_shell_components
	if(!SSapartments.validate_apartment_shell_objects(instance, block_turfs))
		SSapartments.detach_district_block_shell(instance)
		cleanup_failed_district_block_load(instance, stamp_turfs, null, created_atoms, "captured shell postcondition failed", load_window)
		instance.is_loading = FALSE
		return FALSE
	condo_rederive_baseturfs(block_turfs)
	// Belt and braces on lighting: the template's own ChangeTurf and initTemplateBounds() both build these, but a
	// block coming up flat-bright means something in that chain missed, and the count tells us where.
	condo_repair_missing_lighting(block_turfs, "block '[instance.block_instance_id]'")
	var/baseturf_time = REALTIMEOFDAY

	if(register_block_instance(instance, bounds, block_turfs, created_atoms, load_window, stamp_turfs) != TRUE \
		|| load_window.load_window_is_safe(stamp_turfs) != TRUE)
		SSapartments.detach_district_block_shell(instance)
		cleanup_failed_district_block_load(instance, stamp_turfs, null, created_atoms, "block registration violated its exact living-arrival window", load_window)
		instance.is_loading = FALSE
		return FALSE
	if(SSapartments.retire_successful_apartment_load_window(load_window, stamp_turfs, "district block load publication") != TRUE)
		SSapartments.detach_district_block_shell(instance)
		cleanup_failed_district_block_load(instance, stamp_turfs, null, created_atoms, "block load window could not retire before publication", load_window)
		instance.is_loading = FALSE
		return FALSE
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

/// Finalizes a failed replay/spawn load without ever dropping the only references to partial physical evidence.
/// A clean failure releases the still-complete reservation first; only verified release permits runtime unpublish.
/datum/controller/subsystem/districts/proc/cleanup_failed_new_block_instance(
	datum/district/district,
	datum/district_block_instance/instance,
	context,
)
	var/datum/turf_reservation/district_block/reservation = instance?.reservation
	if(QDELETED(district) || QDELETED(instance) || !reservation || QDELETED(reservation))
		if(reservation && !QDELETED(reservation))
			reservation.quarantined = TRUE
			reservation.quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_PHYSICAL
		if(!QDELETED(district) && !QDELETED(instance))
			quarantine_district_unload(district, list(instance), APARTMENT_UNLOAD_FAILURE_PHYSICAL)
		log_runtime("District block '[instance?.block_instance_id || "unknown"]' lost its reservation authority after a failed [context || "load"]; retaining every reachable runtime record.")
		return FALSE

	var/registry_intact = districts[district.district_id] == district \
		&& instance.district_id == district.district_id \
		&& block_instances[instance.block_instance_id] == instance \
		&& blocks_by_building_number[district.district_id]?["[instance.building_number]"] == instance \
		&& (instance.block_instance_id in district.block_instance_ids)
	// footprint_turfs/sky_paint_turfs are immutable geometry caches populated before template load; they are not
	// evidence that any runtime shell was installed and therefore do not prevent a clean guarded release.
	var/has_partial_runtime = instance.is_loaded || instance.is_loading \
		|| length(instance.apartment_shell_components) || length(instance.slots)
	if(!registry_intact || district.quarantined || reservation.quarantined || reservation.server_release_clear_guard || has_partial_runtime)
		reservation.quarantined = TRUE
		reservation.quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_PHYSICAL
		quarantine_district_unload(district, list(instance), reservation.quarantine_reason)
		log_runtime("District block '[instance.block_instance_id]' retained after a failed [context || "load"] because quarantined, partially-installed, or inconsistent registry state remains.")
		return FALSE

	if(reservation.Release(TRUE) != TRUE)
		reservation.quarantined = TRUE
		reservation.quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_PHYSICAL
		quarantine_district_unload(district, list(instance), reservation.quarantine_reason)
		log_runtime("District block '[instance.block_instance_id]' guarded reservation release refused after a failed [context || "load"]; retaining its reservation, instance, and runtime registry evidence.")
		return FALSE
	registry_intact = districts[district.district_id] == district \
		&& instance.reservation == reservation \
		&& block_instances[instance.block_instance_id] == instance \
		&& blocks_by_building_number[district.district_id]?["[instance.building_number]"] == instance \
		&& (instance.block_instance_id in district.block_instance_ids)
	if(!registry_intact || QDELETED(reservation) || length(reservation.reserved_turfs) \
		|| length(reservation.cordon_turfs) || reservation.release_in_progress)
		if(!QDELETED(reservation))
			reservation.quarantined = TRUE
			reservation.quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_AUTHORITY
		quarantine_district_unload(district, list(instance), APARTMENT_UNLOAD_FAILURE_AUTHORITY)
		log_runtime("District block '[instance.block_instance_id]' changed publication during failed-[context || "load"] release; retaining its empty reservation and runtime registry evidence.")
		return FALSE
	if(!release_and_qdel_turf_reservation(reservation))
		reservation.quarantined = TRUE
		reservation.quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_PHYSICAL
		quarantine_district_unload(district, list(instance), reservation.quarantine_reason)
		log_runtime("District block '[instance.block_instance_id]' released its physical claim but final reservation deletion refused after a failed [context || "load"]; retaining runtime registry evidence.")
		return FALSE
	if(districts[district.district_id] != district \
		|| instance.reservation != reservation \
		|| block_instances[instance.block_instance_id] != instance \
		|| blocks_by_building_number[district.district_id]?["[instance.building_number]"] != instance \
		|| !(instance.block_instance_id in district.block_instance_ids))
		quarantine_district_unload(district, list(instance), APARTMENT_UNLOAD_FAILURE_AUTHORITY)
		log_runtime("District block '[instance.block_instance_id]' changed publication during final failed-[context || "load"] reservation disposal; retaining its runtime registry evidence.")
		return FALSE

	instance.reservation = null
	block_instances -= instance.block_instance_id
	blocks_by_building_number[district.district_id] -= "[instance.building_number]"
	district.block_instance_ids -= instance.block_instance_id
	pending_sky_paint -= instance.block_instance_id
	qdel(instance)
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

/// Immutable physical preflight for one district block. Runtime/metadata remains untouched until every target block
/// and every owned apartment transaction has reached this state.
/datum/district_block_physical_unload_plan
	var/datum/weakref/instance_ref
	var/list/footprint_turfs
	var/list/slots
	var/sky_turf_type
	var/failure_reason

/datum/district_block_physical_unload_plan/Destroy()
	instance_ref = null
	footprint_turfs = null
	slots = null
	return ..()

/// Immutable identity captured for one slot before the first district-unload checkpoint can yield.
/datum/district_unload_slot_manifest_entry
	var/datum/district_slot/slot
	var/datum/district_block_instance/block_instance
	var/local_index
	var/slot_index
	var/owner_ckey
	var/owner_slot_index
	var/owner_display_name
	var/owner_key
	var/is_loaded
	var/turf/bottom_left
	var/datum/map_template/condo/loaded_template
	var/list/footprint_turfs
	var/datum/apartment_save_state/save_state
	var/load_generation
	var/expected_owner_registry_slot
	var/expected_active_container

/datum/district_unload_slot_manifest_entry/New(
	datum/district_slot/slot,
	datum/district_block_instance/block_instance,
	local_index,
)
	src.slot = slot
	src.block_instance = block_instance
	src.local_index = local_index
	slot_index = slot?.slot_index
	owner_ckey = slot?.owner_ckey
	owner_slot_index = slot?.owner_slot_index
	owner_display_name = slot?.owner_display_name
	owner_key = owner_ckey ? SSapartments.owner_key(owner_ckey, owner_slot_index) : null
	is_loaded = slot?.is_loaded
	bottom_left = slot?.bottom_left
	loaded_template = slot?.loaded_template
	footprint_turfs = slot?.footprint_turfs?.Copy()
	save_state = slot?.apartment_save_state
	load_generation = save_state?.load_generation
	expected_owner_registry_slot = owner_key ? SSdistricts.slots_by_owner[owner_key] : null
	expected_active_container = owner_key ? SSapartments.active_owned_apartments[owner_key] : null

/datum/district_unload_slot_manifest_entry/Destroy()
	slot = null
	block_instance = null
	bottom_left = null
	loaded_template = null
	footprint_turfs = null
	save_state = null
	expected_owner_registry_slot = null
	expected_active_container = null
	return ..()

/datum/district_unload_slot_manifest_entry/proc/exact_footprint_matches()
	if(isnull(footprint_turfs) != isnull(slot?.footprint_turfs))
		return FALSE
	if(isnull(footprint_turfs))
		return TRUE
	if(length(slot.footprint_turfs) != length(footprint_turfs))
		return FALSE
	for(var/turf_index = 1; turf_index <= length(footprint_turfs); turf_index++)
		if(slot.footprint_turfs[turf_index] != footprint_turfs[turf_index])
			return FALSE
	return TRUE

/// Stable identity survives metadata teardown; mutable physical fields are checked separately before commit.
/datum/district_unload_slot_manifest_entry/proc/identity_matches()
	if(!slot || QDELETED(slot) || !block_instance || QDELETED(block_instance) \
		|| slot.block_instance != block_instance || slot.slot_index != slot_index \
		|| slot.owner_ckey != owner_ckey || slot.owner_slot_index != owner_slot_index \
		|| slot.owner_display_name != owner_display_name)
		return FALSE
	if(owner_key)
		if(SSdistricts.slots_by_owner[owner_key] != expected_owner_registry_slot \
			|| expected_owner_registry_slot != slot)
			return FALSE
	return TRUE

/// Exact live state required until the first irreversible block clear. Checkpoint may advance private authority,
/// but it may not replace the slot/state/session identity or any physical footprint coordinate.
/datum/district_unload_slot_manifest_entry/proc/prephysical_matches(require_unload_guard)
	if(!identity_matches() || slot.is_loaded != is_loaded || slot.is_loading || slot.quarantined \
		|| slot.bottom_left != bottom_left || slot.loaded_template != loaded_template \
		|| !exact_footprint_matches() || slot.apartment_save_state != save_state)
		return FALSE
	var/requires_transaction = is_loaded && owner_key
	if(require_unload_guard)
		if(slot.unload_in_progress != !!requires_transaction \
			|| (!!slot.unload_guard_owner_ref) != !!requires_transaction)
			return FALSE
	else if(slot.unload_in_progress || slot.unload_guard_owner_ref)
		return FALSE
	if(requires_transaction)
		if(!save_state || QDELETED(save_state) || save_state.container_ref?.resolve() != slot \
			|| save_state.owner_key != owner_key || save_state.owner_ckey != ckey(owner_ckey) \
			|| save_state.owner_slot_index != owner_slot_index || save_state.load_generation != load_generation \
			|| save_state.save_in_progress || save_state.unload_in_progress != !!require_unload_guard \
			|| ((!!save_state.unload_guard_owner_ref) != !!require_unload_guard) \
			|| (require_unload_guard && (save_state.unload_guard_owner_ref != slot.unload_guard_owner_ref \
				|| save_state.unload_guard_owner_ref?.resolve() == null)) \
			|| SSapartments.active_owned_apartments[owner_key] != expected_active_container \
			|| expected_active_container != slot)
			return FALSE
	else if(save_state != slot.apartment_save_state || slot.unload_in_progress)
		return FALSE
	return TRUE

/// Whole-batch slot capability. It owns both the exact associative block maps and their frozen traversal order.
/datum/district_unload_slot_manifest
	var/list/instances = list()
	var/list/slot_maps_by_instance = list()
	var/list/entries_by_slot = list()
	var/list/ordered_slots = list()
	var/required_transaction_count = 0
	/// Coordinator-owned arrival authority for the exact union of every block coordinate that may be cleared.
	var/datum/apartment_living_arrival_barrier/living_arrival_barrier
	var/list/living_arrival_barrier_footprint
	var/living_arrival_barrier_sealed = FALSE

/datum/district_unload_slot_manifest/Destroy()
	QDEL_NULL(living_arrival_barrier)
	QDEL_LIST_ASSOC_VAL(entries_by_slot)
	instances = null
	slot_maps_by_instance = null
	entries_by_slot = null
	ordered_slots = null
	living_arrival_barrier_footprint = null
	living_arrival_barrier_sealed = FALSE
	return ..()

/datum/district_unload_slot_manifest/proc/living_arrival_barrier_matches()
	if(!living_arrival_barrier && !living_arrival_barrier_footprint)
		return TRUE
	if(!living_arrival_barrier || !islist(living_arrival_barrier_footprint))
		return FALSE
	return living_arrival_barrier.is_intact(
		living_arrival_barrier_footprint,
		living_arrival_barrier_sealed,
	)

/datum/district_unload_slot_manifest/proc/capture(list/expected_instances)
	if(!islist(expected_instances) || length(instances) || length(slot_maps_by_instance) \
		|| length(entries_by_slot) || length(ordered_slots))
		return FALSE
	var/list/seen_instances = list()
	for(var/datum/district_block_instance/instance as anything in expected_instances)
		if(!instance || QDELETED(instance) || seen_instances[instance] || !islist(instance.slots))
			return FALSE
		seen_instances[instance] = TRUE
		instances += instance
		var/list/frozen_slot_map = instance.slots.Copy()
		slot_maps_by_instance[instance] = frozen_slot_map
		for(var/local_index in frozen_slot_map)
			var/datum/district_slot/slot = frozen_slot_map[local_index]
			if(!slot || QDELETED(slot) || entries_by_slot[slot] || slot.block_instance != instance \
				|| "[slot.slot_index]" != "[local_index]" || slot.is_loading || slot.quarantined \
				|| slot.unload_in_progress || slot.apartment_save_state?.unload_in_progress \
				|| slot.apartment_save_state?.save_in_progress)
				return FALSE
			var/datum/district_unload_slot_manifest_entry/entry = new(slot, instance, local_index)
			entries_by_slot[slot] = entry
			ordered_slots += slot
			if(!entry.prephysical_matches(FALSE))
				return FALSE
			if(entry.is_loaded && entry.owner_key)
				required_transaction_count++
	return length(instances) == length(expected_instances)

/datum/district_unload_slot_manifest/proc/identity_matches(list/expected_instances)
	if(!islist(expected_instances) || length(expected_instances) != length(instances) \
		|| length(slot_maps_by_instance) != length(instances) \
		|| length(entries_by_slot) != length(ordered_slots) \
		|| !living_arrival_barrier_matches())
		return FALSE
	for(var/instance_index = 1; instance_index <= length(instances); instance_index++)
		var/datum/district_block_instance/instance = instances[instance_index]
		if(expected_instances[instance_index] != instance || !instance || QDELETED(instance))
			return FALSE
		var/list/frozen_slot_map = slot_maps_by_instance[instance]
		if(!islist(frozen_slot_map) || !islist(instance.slots) || length(instance.slots) != length(frozen_slot_map))
			return FALSE
		for(var/local_index in frozen_slot_map)
			var/datum/district_slot/slot = frozen_slot_map[local_index]
			var/datum/district_unload_slot_manifest_entry/entry = entries_by_slot[slot]
			if(instance.slots[local_index] != slot || !entry || entry.local_index != local_index \
				|| !entry.identity_matches())
				return FALSE
	return TRUE

/datum/district_unload_slot_manifest/proc/prephysical_matches(list/expected_instances, require_unload_guards)
	if(!identity_matches(expected_instances))
		return FALSE
	for(var/datum/district_slot/slot as anything in ordered_slots)
		var/datum/district_unload_slot_manifest_entry/entry = entries_by_slot[slot]
		if(!entry?.prephysical_matches(require_unload_guards))
			return FALSE
	return TRUE

/// Proves a bijection between every captured loaded-owned slot and every prepared authenticated escrow.
/datum/district_unload_slot_manifest/proc/prepared_transactions_match(list/prepared)
	if(!islist(prepared) || length(prepared) != required_transaction_count)
		return FALSE
	var/list/seen_slots = list()
	for(var/datum/apartment_unload_transaction/transaction as anything in prepared)
		var/datum/district_slot/slot = transaction?.resolve_pinned_container()
		var/datum/district_unload_slot_manifest_entry/entry = entries_by_slot[slot]
		var/datum/apartment_content_escrow/registered_escrow = SSapartments.resolve_active_apartment_content_escrow(transaction)
		if(!entry || seen_slots[slot] || !entry.is_loaded || !entry.owner_key \
			|| !transaction.prepared || transaction.finalized || transaction.save_state != entry.save_state \
			|| transaction.owner_key != entry.owner_key || transaction.owner_ckey != ckey(entry.owner_ckey) \
			|| transaction.owner_slot_index != entry.owner_slot_index \
			|| transaction.expected_generation != entry.load_generation \
			|| !transaction.guard_acquired || !transaction.slot_guard_acquired \
			|| !transaction.guard_capability_matches(TRUE) \
			|| !registered_escrow || transaction.content_escrow != registered_escrow \
			|| registered_escrow.verify_integrity(APARTMENT_ESCROW_PHASE_BOUND) != TRUE)
			return FALSE
		seen_slots[slot] = TRUE
	return length(seen_slots) == required_transaction_count

/datum/controller/subsystem/districts/proc/build_district_block_physical_unload_plan(
	datum/district_block_instance/instance,
	datum/district_unload_slot_manifest/slot_manifest,
)
	if(!instance || !instance.is_loaded || instance.is_loading)
		return null
	var/list/frozen_slot_map = slot_manifest?.slot_maps_by_instance[instance]
	if(!islist(frozen_slot_map))
		return null
	var/datum/district_definition/definition = district_definitions[instance.district_id]
	var/sky_type = definition?.sky_turf_type || instance.reservation?.turf_type
	var/list/footprint = get_block_footprint_turfs(instance)
	if(!ispath(sky_type, /turf) || !length(footprint) || !SSapartments.validate_apartment_shell_objects(instance, footprint))
		return null
	var/list/footprint_lookup = list()
	for(var/turf/current as anything in footprint)
		if(!current)
			return null
		footprint_lookup[current] = TRUE
	var/list/block_slots = list()
	for(var/local_index in frozen_slot_map)
		var/datum/district_slot/slot = frozen_slot_map[local_index]
		if(instance.slots[local_index] != slot)
			return null
		if(!slot || slot.is_loading || slot.quarantined)
			return null
		block_slots += slot
		if(!length(slot.footprint_turfs))
			continue
		for(var/turf/slot_turf as anything in slot.footprint_turfs)
			if(!footprint_lookup[slot_turf])
				return null
		if(!SSapartments.validate_apartment_shell_objects(slot, slot.footprint_turfs))
			return null
		var/datum/apartment_layout_policy/layout = SSapartments.get_apartment_layout(slot)
		if(layout && !layout.validate_structural_floors())
			return null
	var/datum/district_block_physical_unload_plan/plan = new
	plan.instance_ref = WEAKREF(instance)
	plan.footprint_turfs = footprint.Copy()
	plan.slots = block_slots
	plan.sky_turf_type = sky_type
	return plan

/// Recursively evacuates the union of all doomed block footprints after every preflight/checkpoint has passed.
/// The coordinator acquires one exact-union destination barrier before the first occupant moves. Per-apartment
/// barriers continue to protect captured container graphs, while this token also covers vacant slots and margins.
/datum/controller/subsystem/districts/proc/evacuate_district_physical_unload(
	list/block_plans,
	list/content_escrows,
	datum/district_unload_slot_manifest/slot_manifest,
)
	if(!slot_manifest || slot_manifest.living_arrival_barrier || slot_manifest.living_arrival_barrier_footprint)
		return FALSE
	var/list/doomed_footprint = list()
	for(var/datum/district_block_physical_unload_plan/plan as anything in block_plans)
		if(!plan || !length(plan.footprint_turfs))
			return FALSE
		for(var/turf/current as anything in plan.footprint_turfs)
			if(!current)
				return FALSE
			doomed_footprint |= current
	if(!length(doomed_footprint))
		return FALSE
	var/datum/apartment_living_arrival_barrier/union_barrier = new(doomed_footprint)
	if(!union_barrier.is_intact(doomed_footprint))
		qdel(union_barrier)
		return FALSE
	slot_manifest.living_arrival_barrier = union_barrier
	slot_manifest.living_arrival_barrier_footprint = doomed_footprint.Copy()
	if(!evacuate_reservation_occupants(
		doomed_footprint,
		content_escrows = content_escrows,
		extra_barriers = list(union_barrier),
	))
		return FALSE
	if(!union_barrier.seal_after_evacuation(slot_manifest.living_arrival_barrier_footprint))
		return FALSE
	slot_manifest.living_arrival_barrier_sealed = TRUE
	// District evacuation replaces the single-unit transaction's evacuation call, so seal every owned-slot token
	// here before ejection/seizure requires its no-living postcondition.
	for(var/datum/apartment_content_escrow/content_escrow as anything in content_escrows)
		if(!content_escrow?.seal_living_arrival_barrier() \
			|| !union_barrier.is_intact(slot_manifest.living_arrival_barrier_footprint, TRUE))
			return FALSE
	return union_barrier.is_intact(slot_manifest.living_arrival_barrier_footprint, TRUE)

/// Synchronous no-yield physical commit. Each coordinate relinquishes only its own slot/block components immediately
/// before trusted sky replacement; every not-yet-cleared coordinate retains old protection.
/datum/controller/subsystem/districts/proc/apply_district_block_physical_unload(
	datum/district_block_physical_unload_plan/plan,
	datum/apartment_living_arrival_barrier/living_arrival_barrier,
	list/living_arrival_barrier_footprint,
)
	var/datum/district_block_instance/instance = plan?.instance_ref?.resolve()
	if(!instance || !length(plan.footprint_turfs) || apartment_footprint_contains_living(plan.footprint_turfs))
		return FALSE
	if(!living_arrival_barrier \
		|| !living_arrival_barrier.is_intact(living_arrival_barrier_footprint, TRUE) \
		|| !living_arrival_barrier.covers_footprint(plan.footprint_turfs))
		return FALSE
	condo_atmos_prepass(plan.footprint_turfs)
	condo_clear_turf_self_registrations(plan.footprint_turfs)
	for(var/turf/current as anything in plan.footprint_turfs)
		if(!current || length(current.get_all_contents_type(/mob/living)) \
			|| !living_arrival_barrier.is_continuation_intact(TRUE))
			return FALSE
		var/x = current.x
		var/y = current.y
		var/z = current.z
		var/list/slot_retired_parents = list()
		for(var/datum/district_slot/slot as anything in plan.slots)
			if(current in slot.footprint_turfs)
				slot_retired_parents[slot] = SSapartments.get_apartment_shell_objects_at_turf(slot, current)
				SSapartments.retire_apartment_shell_components_at_turf(slot, current)
		var/list/block_retired_parents = SSapartments.get_apartment_shell_objects_at_turf(instance, current)
		SSapartments.retire_apartment_shell_components_at_turf(instance, current)
		var/clear_succeeded = !!current.empty(
			plan.sky_turf_type,
			list(plan.sky_turf_type),
			flags = CHANGETURF_INHERIT_AIR | CHANGETURF_INHERIT_MOUNTS | CHANGETURF_IGNORE_APARTMENT_SHELL,
			clear_guard = living_arrival_barrier,
		)
		var/turf/replaced = locate(x, y, z)
		var/coordinate_cleared = clear_succeeded && replaced \
			&& replaced.type == plan.sky_turf_type \
			&& !length(replaced.get_all_contents_type(/mob/living))
		if(coordinate_cleared)
			for(var/obj/remaining as anything in replaced)
				if(!QDELETED(remaining))
					coordinate_cleared = FALSE
					break
		if(!coordinate_cleared)
			var/turf/surviving_turf = replaced || current
			var/recaptured = TRUE
			for(var/datum/district_slot/slot as anything in slot_retired_parents)
				if(!SSapartments.recapture_apartment_shell_objects_at_turf(slot, surviving_turf, slot_retired_parents[slot]))
					recaptured = FALSE
			if(!SSapartments.recapture_apartment_shell_objects_at_turf(instance, surviving_turf, block_retired_parents))
				recaptured = FALSE
			plan.failure_reason = recaptured ? APARTMENT_UNLOAD_FAILURE_PHYSICAL : APARTMENT_UNLOAD_FAILURE_PROTECTION
			if(!recaptured)
				log_runtime("District block '[instance.block_instance_id]' failed to recapture a surviving shell object at [AREACOORD(surviving_turf)].")
			return FALSE
	return living_arrival_barrier.is_intact(living_arrival_barrier_footprint, TRUE)

/datum/controller/subsystem/districts/proc/quarantine_district_unload(
	datum/district/district,
	list/instances,
	reason,
	datum/district_unload_slot_manifest/slot_manifest,
)
	if(!district)
		return
	var/already_quarantined = district.quarantined
	district.quarantined = TRUE
	if(!district.quarantine_reason)
		district.quarantine_reason = reason
	district.is_unloading = TRUE
	if(slot_manifest)
		for(var/datum/district_slot/slot as anything in slot_manifest.ordered_slots)
			if(!slot || QDELETED(slot))
				continue
			slot.quarantined = TRUE
			if(!slot.quarantine_reason)
				slot.quarantine_reason = district.quarantine_reason
	else
		for(var/datum/district_block_instance/instance as anything in instances)
			for(var/local_index in instance.slots)
				var/datum/district_slot/slot = instance.slots[local_index]
				slot.quarantined = TRUE
				if(!slot.quarantine_reason)
					slot.quarantine_reason = district.quarantine_reason
	if(!already_quarantined)
		log_runtime("District '[district.district_id]' quarantined during physical unload: [district.quarantine_reason].")

/// Whether this is the one exact claim-owned top-up block allowed through the otherwise-closed district unload
/// gate. The transition and fresh block identities are both capabilities: public callers cannot opt in with a flag.
/datum/controller/subsystem/districts/proc/is_claim_top_up_unload_authorized(
	datum/district_claim_transition/transition,
	datum/district/district,
	datum/district_block_instance/instance,
)
	if(!transition || QDELETED(transition) || istype(transition, /datum/district_sale_transition) || !district || !instance \
		|| transition.owner_subsystem != src \
		|| transition.phase != APARTMENT_CLAIM_PHASE_TOP_UP \
		|| transition.district != district \
		|| district.is_loading || district.quarantined \
		|| district.claim_in_progress != transition \
		|| claim_transitions_by_owner[transition.owner_key] != transition \
		|| slots_by_owner[transition.owner_key] \
		|| transition.top_up_block_instance != instance \
		|| instance.district_id != district.district_id \
		|| block_instances[instance.block_instance_id] != instance \
		|| !(instance.block_instance_id in district.block_instance_ids) \
		|| transition.slot?.block_instance != transition.block_instance \
		|| transition.block_instance?.district_id != district.district_id \
		|| get_slot_by_unit_number(district.district_id, transition.block_instance?.building_number, transition.slot?.unit_number) != transition.slot \
		|| transition.slot?.mailbox != transition.mailbox \
		|| !isnull(transition.slot?.owner_ckey) \
		|| !isnull(transition.slot?.owner_slot_index) \
		|| !isnull(transition.slot?.owner_display_name) \
		|| transition.slot?.owner_locked \
		|| transition.slot?.is_loading || transition.slot?.unload_in_progress || transition.slot?.quarantined \
		|| transition.block_instance?.is_loading \
		|| (transition.mailbox && (!isnull(transition.mailbox.owner_ckey) || !isnull(transition.mailbox.owner_slot_index))) \
		|| owner_key(transition.owner_ckey, transition.owner_slot_index) != transition.owner_key)
		return FALSE
	return TRUE

/// Revalidates the claim boundary for a district unload coordinator. With no claim, no capability may be supplied;
/// with a claim, only its one explicitly-bound top-up block is eligible.
/datum/controller/subsystem/districts/proc/is_district_unload_transition_current(
	datum/district/district,
	list/instances,
	datum/district_claim_transition/claim_transition,
	datum/district_unload_slot_manifest/slot_manifest,
	require_prephysical_slot_state = FALSE,
)
	if(!district || !islist(instances) || district.is_loading || !district.is_unloading || district.quarantined)
		return FALSE
	var/list/seen_instances = list()
	for(var/datum/district_block_instance/instance as anything in instances)
		if(!instance || QDELETED(instance) || seen_instances[instance] \
			|| instance.district_id != district.district_id \
			|| block_instances[instance.block_instance_id] != instance \
			|| !(instance.block_instance_id in district.block_instance_ids) \
			|| instance.is_loading || !instance.is_loaded)
			return FALSE
		seen_instances[instance] = TRUE
	if(slot_manifest)
		if(require_prephysical_slot_state)
			if(!slot_manifest.prephysical_matches(instances, TRUE))
				return FALSE
		else if(!slot_manifest.identity_matches(instances))
			return FALSE
	if(!district.claim_in_progress)
		return isnull(claim_transition)
	return length(instances) == 1 \
		&& is_claim_top_up_unload_authorized(claim_transition, district, instances[1])

/datum/controller/subsystem/districts/proc/release_district_apartment_transactions(list/prepared)
	for(var/datum/apartment_unload_transaction/transaction as anything in prepared)
		// The coordinator explicitly resolves every valid escrow before this tail. Never let guard release start a
		// second, potentially yielding recovery operation while the district batch is being disposed.
		transaction.release_guard(FALSE)
	SSapartments.dispose_apartment_unload_transactions(prepared)

/// One failure tail for every global district phase. Before the first sky replacement, every prepared transaction
/// restores (or reconstructs from) its retained authenticated snapshot. Once physical commit starts, every escrow
/// instead remains quarantined evidence; a reachable partial district is never reconstructed underneath survivors.
/datum/controller/subsystem/districts/proc/abort_district_unload(
	datum/district/district,
	list/instances,
	list/prepared,
	list/block_plans,
	reason,
	datum/district_unload_slot_manifest/slot_manifest,
	physical_commit_started = FALSE,
	quarantine_immediately = FALSE,
)
	if(physical_commit_started || quarantine_immediately)
		quarantine_district_unload(district, instances, reason, slot_manifest)
	var/all_escrows_resolved = TRUE
	for(var/datum/apartment_unload_transaction/transaction as anything in prepared)
		transaction.failure_reason ||= reason
		var/datum/apartment_content_escrow/content_escrow = transaction.resolve_registered_content_escrow()
		if(!istype(content_escrow) || QDELETED(content_escrow) || transaction.content_escrow != content_escrow)
			all_escrows_resolved = FALSE
			continue
		if(transaction.resolve_content_escrow_failure(transaction.failure_reason) != TRUE)
			all_escrows_resolved = FALSE
	if(!all_escrows_resolved)
		quarantine_district_unload(district, instances, reason || APARTMENT_UNLOAD_FAILURE_ESCROW, slot_manifest)
	if(slot_manifest?.living_arrival_barrier \
		&& (physical_commit_started || quarantine_immediately || !all_escrows_resolved))
		SSapartments.retain_unresolved_living_arrival_barrier(
			slot_manifest.living_arrival_barrier,
			slot_manifest.living_arrival_barrier_footprint,
			reason,
		)
		// Retention is deliberately fail-safe: even a corrupted token remains strongly held instead of being released
		// around a quarantined, partially-cleared district.
		slot_manifest.living_arrival_barrier = null
		slot_manifest.living_arrival_barrier_footprint = null
	QDEL_LIST(block_plans)
	release_district_apartment_transactions(prepared)
	QDEL_NULL(slot_manifest)
	return FALSE

/// Shared coordinator for one or many blocks. Every controllable phase finishes globally before the next begins.
/datum/controller/subsystem/districts/proc/unload_district_block_set(
	datum/district/district,
	list/instances,
	reason,
	datum/district_claim_transition/claim_transition,
)
	if(!is_district_unload_transition_current(district, instances, claim_transition))
		return FALSE
	var/datum/district_unload_slot_manifest/slot_manifest = new
	if(!slot_manifest.capture(instances) \
		|| !is_district_unload_transition_current(district, instances, claim_transition, slot_manifest, FALSE))
		qdel(slot_manifest)
		return FALSE
	var/list/slots_to_unload = slot_manifest.ordered_slots.Copy()
	var/list/prepared = SSapartments.prepare_district_unload_transactions(slots_to_unload, reason)
	if(isnull(prepared))
		qdel(slot_manifest)
		return FALSE
	// prepare() checkpoints content and may yield to arbitrary apartment callbacks. Never carry a stale claim
	// capability across that boundary into occupant or shell mutation.
	if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest, TRUE) \
		|| !slot_manifest.prepared_transactions_match(prepared))
		return abort_district_unload(
			district,
			instances,
			prepared,
			null,
			APARTMENT_CLAIM_FAILURE_STALE,
			slot_manifest,
			quarantine_immediately = TRUE,
		)

	// Freeze the district-clear mode into every escrow before any callback-capable physical planner can run.
	for(var/datum/apartment_unload_transaction/transaction as anything in prepared)
		var/mode_configured = transaction.configure_physical_mode(TRUE)
		if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest, TRUE))
			return abort_district_unload(
				district,
				instances,
				prepared,
				null,
				APARTMENT_CLAIM_FAILURE_STALE,
				slot_manifest,
				quarantine_immediately = TRUE,
			)
		if(mode_configured != TRUE)
			transaction.failure_reason = APARTMENT_UNLOAD_FAILURE_PREFLIGHT
			return abort_district_unload(
				district,
				instances,
				prepared,
				null,
				transaction.failure_reason,
				slot_manifest,
			)

	// Physical apartment preflight consumes each transaction's retained authenticated snapshot. No later store read
	// can substitute different content after the checkpoint, and neither blocks nor occupants move until all pass.
	for(var/datum/apartment_unload_transaction/transaction as anything in prepared)
		var/preflight_succeeded = transaction.preflight_physical_unload()
		if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest, TRUE))
			return abort_district_unload(
				district,
				instances,
				prepared,
				null,
				APARTMENT_CLAIM_FAILURE_STALE,
				slot_manifest,
				quarantine_immediately = TRUE,
			)
		if(!preflight_succeeded)
			transaction.failure_reason = APARTMENT_UNLOAD_FAILURE_PREFLIGHT
			return abort_district_unload(
				district,
				instances,
				prepared,
				null,
				transaction.failure_reason,
				slot_manifest,
			)

	var/list/block_plans = list()
	for(var/datum/district_block_instance/instance as anything in instances)
		var/datum/district_block_physical_unload_plan/plan = build_district_block_physical_unload_plan(instance, slot_manifest)
		// Test templates and future physical planners may yield. The claim token and every registry identity are a
		// capability, so reauthenticate them before trusting either a successful or failed planner result.
		if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest, TRUE))
			QDEL_NULL(plan)
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				APARTMENT_CLAIM_FAILURE_STALE,
				slot_manifest,
				quarantine_immediately = TRUE,
			)
		if(!plan)
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				APARTMENT_UNLOAD_FAILURE_PREFLIGHT,
				slot_manifest,
			)
		block_plans += plan

	// Freeze the exact escrow identities now. A duplicate or missing identity would make union evacuation/seizure
	// ambiguous, so fail before moving either a living occupant or persistent root.
	var/list/content_escrows = list()
	for(var/datum/apartment_unload_transaction/transaction as anything in prepared)
		var/datum/apartment_content_escrow/content_escrow = transaction.resolve_registered_content_escrow()
		if(!istype(content_escrow) || QDELETED(content_escrow) || transaction.content_escrow != content_escrow \
			|| (content_escrow in content_escrows))
			transaction.failure_reason = APARTMENT_UNLOAD_FAILURE_ESCROW
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				transaction.failure_reason,
				slot_manifest,
				quarantine_immediately = TRUE,
			)
		content_escrows += content_escrow

	// Every retained graph enters EVACUATING before the union helper can inspect occupants. If a later phase fails,
	// the shared abort tail resolves every earlier transition as one pre-commit batch.
	for(var/datum/apartment_unload_transaction/transaction as anything in prepared)
		var/transition_succeeded = transaction.transition_to_evacuation()
		if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest, TRUE))
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				APARTMENT_CLAIM_FAILURE_STALE,
				slot_manifest,
				quarantine_immediately = TRUE,
			)
		if(transition_succeeded != TRUE)
			transaction.failure_reason = APARTMENT_UNLOAD_FAILURE_ESCROW
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				transaction.failure_reason,
				slot_manifest,
			)

	var/evacuation_succeeded = evacuate_district_physical_unload(block_plans, content_escrows, slot_manifest)
	if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest, TRUE))
		return abort_district_unload(
			district,
			instances,
			prepared,
			block_plans,
			APARTMENT_CLAIM_FAILURE_STALE,
			slot_manifest,
			quarantine_immediately = TRUE,
		)
	if(!evacuation_succeeded)
		return abort_district_unload(
			district,
			instances,
			prepared,
			block_plans,
			APARTMENT_UNLOAD_FAILURE_EVACUATION,
			slot_manifest,
		)

	// Preserve blacklisted-object recovery before the persistent graph is recanonicalized and seized.
	for(var/datum/apartment_unload_transaction/transaction as anything in prepared)
		var/ejection_succeeded = transaction.eject_blacklisted_contents()
		if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest, TRUE))
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				APARTMENT_CLAIM_FAILURE_STALE,
				slot_manifest,
				quarantine_immediately = TRUE,
			)
		if(ejection_succeeded != TRUE)
			transaction.failure_reason = APARTMENT_UNLOAD_FAILURE_ESCROW
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				transaction.failure_reason,
				slot_manifest,
			)

	// No district coordinate may be cleared until every owned slot's exact root graph is isolated. A later seizure
	// failure restores every earlier slot from the same authenticated batch through abort_district_unload().
	for(var/datum/apartment_unload_transaction/transaction as anything in prepared)
		var/seizure_succeeded = transaction.seize_content_escrow()
		if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest, TRUE))
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				APARTMENT_CLAIM_FAILURE_STALE,
				slot_manifest,
				quarantine_immediately = TRUE,
			)
		if(seizure_succeeded != TRUE)
			transaction.failure_reason = APARTMENT_UNLOAD_FAILURE_ESCROW
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				transaction.failure_reason,
				slot_manifest,
			)

	// Enter the reversible PHYSICAL-ready state globally, then prove that every transaction can publish its
	// irreversible flag. A failed preparation still resolves as prephysical because no flag and no coordinate have
	// crossed the commit boundary yet.
	var/physical_commit_started = FALSE
	for(var/datum/apartment_unload_transaction/transaction as anything in prepared)
		var/preparation_succeeded = transaction.prepare_physical_commit()
		if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest, TRUE))
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				APARTMENT_CLAIM_FAILURE_STALE,
				slot_manifest,
				quarantine_immediately = TRUE,
			)
		if(preparation_succeeded != TRUE)
			transaction.failure_reason = APARTMENT_UNLOAD_FAILURE_ESCROW
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				transaction.failure_reason,
				slot_manifest,
			)

	for(var/datum/apartment_unload_transaction/transaction as anything in prepared)
		var/can_publish = transaction.can_publish_physical_commit()
		if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest, TRUE))
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				APARTMENT_CLAIM_FAILURE_STALE,
				slot_manifest,
				quarantine_immediately = TRUE,
			)
		if(can_publish != TRUE)
			transaction.failure_reason = APARTMENT_UNLOAD_FAILURE_ESCROW
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				transaction.failure_reason,
				slot_manifest,
			)

	// This is the final callback-capable check before commit publication. From the first publish through the first
	// block clear the coordinator performs only synchronous capability publication and trusted physical mutation.
	if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest, TRUE))
		return abort_district_unload(
			district,
			instances,
			prepared,
			block_plans,
			APARTMENT_CLAIM_FAILURE_STALE,
			slot_manifest,
			quarantine_immediately = TRUE,
		)

	for(var/datum/apartment_unload_transaction/transaction as anything in prepared)
		if(transaction.publish_physical_commit_started() != TRUE)
			transaction.failure_reason = APARTMENT_UNLOAD_FAILURE_ESCROW
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				transaction.failure_reason,
				slot_manifest,
				physical_commit_started = physical_commit_started,
				quarantine_immediately = TRUE,
			)
		physical_commit_started = TRUE

	// The district block commit exists even when every target slot is vacant and therefore has no content escrow.
	physical_commit_started = TRUE
	for(var/datum/district_block_physical_unload_plan/plan as anything in block_plans)
		var/physical_apply_succeeded = apply_district_block_physical_unload(
			plan,
			slot_manifest.living_arrival_barrier,
			slot_manifest.living_arrival_barrier_footprint,
		)
		if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest))
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				APARTMENT_CLAIM_FAILURE_STALE,
				slot_manifest,
				physical_commit_started = physical_commit_started,
			)
		if(!physical_apply_succeeded)
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				plan.failure_reason || APARTMENT_UNLOAD_FAILURE_PHYSICAL,
				slot_manifest,
				physical_commit_started = physical_commit_started,
			)

	// Every target coordinate is now district sky. Runtime tracking detaches globally before metadata commits.
	for(var/datum/apartment_unload_transaction/transaction as anything in prepared)
		var/runtime_detach_succeeded = transaction.detach_runtime_tracking()
		if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest))
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				APARTMENT_CLAIM_FAILURE_STALE,
				slot_manifest,
				physical_commit_started = physical_commit_started,
			)
		if(!runtime_detach_succeeded)
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				APARTMENT_UNLOAD_FAILURE_RUNTIME_DETACH,
				slot_manifest,
				physical_commit_started = physical_commit_started,
			)

	for(var/datum/apartment_unload_transaction/transaction as anything in prepared)
		var/metadata_transition_succeeded = transaction.transition_to_metadata()
		if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest))
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				APARTMENT_CLAIM_FAILURE_STALE,
				slot_manifest,
				physical_commit_started = physical_commit_started,
			)
		if(metadata_transition_succeeded != TRUE)
			transaction.failure_reason = APARTMENT_UNLOAD_FAILURE_ESCROW
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				transaction.failure_reason,
				slot_manifest,
				physical_commit_started = physical_commit_started,
			)

	for(var/datum/apartment_unload_transaction/transaction as anything in prepared)
		var/metadata_commit_succeeded = transaction.commit_unloaded_metadata()
		if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest))
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				APARTMENT_CLAIM_FAILURE_STALE,
				slot_manifest,
				physical_commit_started = physical_commit_started,
			)
		if(!metadata_commit_succeeded)
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				APARTMENT_UNLOAD_FAILURE_METADATA,
				slot_manifest,
				physical_commit_started = physical_commit_started,
			)

	// Validate terminal success for every holder before deleting one exact original. Cleanup may run qdel callbacks,
	// but it retains each authenticated recovery record until the entire frozen district runtime has torn down.
	for(var/datum/apartment_unload_transaction/transaction as anything in prepared)
		var/success_preparation_succeeded = transaction.prepare_content_escrow_success()
		if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest))
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				APARTMENT_CLAIM_FAILURE_STALE,
				slot_manifest,
				physical_commit_started = physical_commit_started,
			)
		if(success_preparation_succeeded != TRUE)
			transaction.failure_reason = APARTMENT_UNLOAD_FAILURE_ESCROW
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				transaction.failure_reason,
				slot_manifest,
				physical_commit_started = physical_commit_started,
			)

	for(var/datum/apartment_unload_transaction/transaction as anything in prepared)
		var/success_cleanup_succeeded = transaction.cleanup_content_escrow_success()
		if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest))
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				APARTMENT_CLAIM_FAILURE_STALE,
				slot_manifest,
				physical_commit_started = physical_commit_started,
			)
		if(success_cleanup_succeeded != TRUE)
			transaction.failure_reason = APARTMENT_UNLOAD_FAILURE_ESCROW
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				transaction.failure_reason,
				slot_manifest,
				physical_commit_started = physical_commit_started,
			)

	// Runtime teardown traverses only the captured slot/instance identities. Reauthenticate after every helper that
	// can synchronously invoke lifecycle callbacks, while every escrow still retains its recovery record.
	for(var/datum/district_slot/slot as anything in slot_manifest.ordered_slots)
		SSapartments.detach_apartment_persistence_trackers(slot)
		if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest))
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				APARTMENT_CLAIM_FAILURE_STALE,
				slot_manifest,
				physical_commit_started = physical_commit_started,
			)
		SSapartments.unregister_slot_cap_signals(slot)
		if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest))
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				APARTMENT_CLAIM_FAILURE_STALE,
				slot_manifest,
				physical_commit_started = physical_commit_started,
			)
		SSapartments.detach_apartment_layout(slot)
		if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest))
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				APARTMENT_CLAIM_FAILURE_STALE,
				slot_manifest,
				physical_commit_started = physical_commit_started,
			)
		SSapartments.detach_apartment_shell_objects(slot)
		if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest))
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				APARTMENT_CLAIM_FAILURE_STALE,
				slot_manifest,
				physical_commit_started = physical_commit_started,
			)
		SSapartments.clear_apartment_save_state(slot)
		if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest))
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				APARTMENT_CLAIM_FAILURE_STALE,
				slot_manifest,
				physical_commit_started = physical_commit_started,
			)

	for(var/datum/district_block_instance/instance as anything in slot_manifest.instances)
		SSapartments.detach_district_block_shell(instance)
		if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest))
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				APARTMENT_CLAIM_FAILURE_STALE,
				slot_manifest,
				physical_commit_started = physical_commit_started,
			)

	if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest))
		return abort_district_unload(
			district,
			instances,
			prepared,
			block_plans,
			APARTMENT_CLAIM_FAILURE_STALE,
			slot_manifest,
			physical_commit_started = physical_commit_started,
		)

	// Preflight every final publication before resolving one holder. The final loop is deliberately no-yield and
	// continues past an impossible false return so internal corruption cannot abandon later prepared transactions.
	for(var/datum/apartment_unload_transaction/transaction as anything in prepared)
		var/can_finalize = transaction.can_finalize_content_escrow_success()
		if(!is_district_unload_transition_current(district, instances, claim_transition, slot_manifest))
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				APARTMENT_CLAIM_FAILURE_STALE,
				slot_manifest,
				physical_commit_started = physical_commit_started,
			)
		if(can_finalize != TRUE)
			transaction.failure_reason = APARTMENT_UNLOAD_FAILURE_ESCROW
			return abort_district_unload(
				district,
				instances,
				prepared,
				block_plans,
				transaction.failure_reason,
				slot_manifest,
				physical_commit_started = physical_commit_started,
			)

	var/finalization_failed = FALSE
	for(var/datum/apartment_unload_transaction/transaction as anything in prepared)
		if(transaction.finalize_content_escrow_success() == TRUE)
			continue
		transaction.failure_reason = APARTMENT_UNLOAD_FAILURE_ESCROW
		finalization_failed = TRUE
		quarantine_district_unload(district, instances, transaction.failure_reason, slot_manifest)
	if(finalization_failed)
		return abort_district_unload(
			district,
			instances,
			prepared,
			block_plans,
			APARTMENT_UNLOAD_FAILURE_ESCROW,
			slot_manifest,
			physical_commit_started = physical_commit_started,
			quarantine_immediately = TRUE,
		)

	// Publish the now-unloaded runtime state as one no-yield tail after every callback boundary and escrow commit.
	for(var/datum/district_slot/slot as anything in slot_manifest.ordered_slots)
		slot.mailbox = null
		slot.front_door = null
		slot.is_loaded = FALSE
		slot.loaded_template = null
		slot.bottom_left = null
		slot.footprint_turfs = null
	for(var/datum/district_block_instance/instance as anything in slot_manifest.instances)
		instance.is_loaded = FALSE

	QDEL_LIST(block_plans)
	release_district_apartment_transactions(prepared)
	QDEL_NULL(slot_manifest)
	return TRUE

/// Tears down one block through the same all-phases coordinator used by whole-district unload.
/datum/controller/subsystem/districts/proc/unload_block_instance(
	datum/district_block_instance/instance,
	datum/district_claim_transition/claim_transition,
)
	var/datum/district/district = instance ? districts[instance.district_id] : null
	var/authorized_claim_top_up = is_claim_top_up_unload_authorized(claim_transition, district, instance)
	// Transition rejection deliberately precedes the idempotent unloaded return: an active load must never be
	// mistaken for an already-complete unload, and only the exact top-up capability may cross a live claim gate.
	if(!instance || !district || block_instances[instance.block_instance_id] != instance \
		|| !(instance.block_instance_id in district.block_instance_ids) || instance.is_loading \
		|| district.is_loading || district.is_unloading || district.quarantined \
		|| (district.claim_in_progress && !authorized_claim_top_up) \
		|| (!district.claim_in_progress && claim_transition))
		return FALSE
	if(!instance.is_loaded)
		return TRUE
	district.is_unloading = TRUE
	var/success = unload_district_block_set(district, list(instance), "district_block_unload", claim_transition)
	if(claim_transition && !is_claim_top_up_unload_authorized(claim_transition, district, instance))
		quarantine_district_claim_transition(district, APARTMENT_CLAIM_FAILURE_STALE)
	if(!district.quarantined)
		district.is_unloading = FALSE
	return success

/// Clears every unpinned loaded block as one checkpoint/preflight/evacuation/physical/detach/metadata transaction.
/datum/controller/subsystem/districts/proc/unload_district_blocks(district_id)
	var/datum/district/district = districts[district_id]
	if(!district || district.is_loading || district.is_unloading || district.quarantined || district.claim_in_progress)
		return FALSE
	district.is_unloading = TRUE
	var/list/instances = list()
	var/pinned_count = 0
	var/slot_count = 0
	for(var/block_instance_id in district.block_instance_ids)
		var/datum/district_block_instance/instance = block_instances[block_instance_id]
		if(!instance)
			continue
		if(instance.is_pinned)
			pinned_count++
			continue
		if(!instance.is_loaded)
			continue
		instances += instance
		slot_count += length(instance.slots)
	if(!unload_district_block_set(district, instances, "whole_district_unload"))
		if(!district.quarantined)
			district.is_unloading = FALSE
		log_runtime("District '[district_id]' unload aborted before a complete protected teardown.")
		return FALSE
	district.is_loaded = FALSE
	district.is_unloading = FALSE
	log_game("District '[district_id]' unloaded ([length(instances)] block(s), [slot_count] slot(s)), [pinned_count] pinned block(s) kept.")
	return TRUE

/// Keeps this district's first preload_block_count blocks standing as pinned founding blocks and reverts the rest.
/// Runs once, at the end of the district's own boot pass.
/datum/controller/subsystem/districts/proc/pin_founding_blocks(datum/district_definition/definition)
	var/datum/district/district = definition ? districts[definition.district_id] : null
	if(!district || district.is_loading || district.is_unloading || district.quarantined || district.claim_in_progress)
		return FALSE
	var/pinned = 0
	var/list/excess_loaded_instances = list()
	for(var/block_instance_id in district.block_instance_ids)
		var/datum/district_block_instance/instance = block_instances[block_instance_id]
		if(!instance)
			continue
		if(pinned < definition.preload_block_count)
			instance.is_pinned = TRUE
			pinned++
			continue
		instance.is_pinned = FALSE
		if(instance.is_loaded)
			excess_loaded_instances += instance

	// One coordinator owns every excess replay block. A later preflight failure therefore cannot follow an earlier
	// physical commit, and a post-commit failure retains the coordinator's quarantine/unload gate.
	if(length(excess_loaded_instances))
		district.is_unloading = TRUE
		if(!unload_district_block_set(district, excess_loaded_instances, "boot_pin_unload"))
			district.is_loaded = TRUE
			if(!district.quarantined)
				district.is_unloading = FALSE
			log_runtime("District '[definition.district_id]' boot pinning aborted while unloading [length(excess_loaded_instances)] excess replayed block(s).")
			return FALSE
	district.is_loaded = FALSE
	district.is_unloading = FALSE
	log_game("District '[definition.district_id]' pinned [pinned]/[definition.preload_block_count] founding block(s) at boot.")
	return TRUE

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
		if(district.is_loading || district.is_unloading || district.quarantined || district.claim_in_progress || is_district_occupied(district_id))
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
			if(!district.is_loaded && !unload_block_instance(fresh))
				return FALSE
		return TRUE
	return FALSE

/// Ensures every recorded block in a district is physically loaded - idempotent. A partial reload never publishes
/// district loadedness: exact per-block truth is retained behind quarantine for administrator recovery.
/datum/controller/subsystem/districts/proc/ensure_district_loaded(district_id)
	var/datum/district/district = districts[district_id]
	if(!district || district.quarantined || district.claim_in_progress)
		return FALSE
	if(district.is_unloading)
		UNTIL(!district.is_unloading || district.quarantined)
	if(districts[district_id] != district || district.quarantined || district.claim_in_progress)
		return FALSE
	if(district.is_loading)
		UNTIL(!district.is_loading || district.quarantined)
	if(districts[district_id] != district || district.quarantined || district.claim_in_progress)
		return FALSE
	if(district.is_loaded)
		return TRUE
	district.is_loading = TRUE

	cancel_pending_district_unload(district_id, "district loading")

	var/load_succeeded = TRUE
	var/list/required_block_ids = district.block_instance_ids.Copy()
	var/list/resolved_instances = list()
	for(var/block_instance_id in required_block_ids)
		var/datum/district_block_instance/instance = block_instances[block_instance_id]
		if(!instance || instance.district_id != district_id)
			log_game("District '[district_id]' could not resolve required block '[block_instance_id]' during reload.")
			load_succeeded = FALSE
			break
		resolved_instances += instance
		if(!load_block_instance(instance) || !instance.is_loaded)
			log_game("District '[district_id]' failed to reload block '[block_instance_id]'.")
			load_succeeded = FALSE
			break
		// load_block_instance() can yield. Reauthenticate the coordinator before attempting another block.
		if(districts[district_id] != district || district.quarantined || district.is_unloading || district.claim_in_progress \
			|| block_instances[block_instance_id] != instance)
			load_succeeded = FALSE
			break

	// A yielded load may have replaced or reordered the required-id ledger. Success requires the same complete,
	// ordered set and every entry to resolve to a physically loaded instance at the final publication boundary.
	if(load_succeeded && !deep_compare_list(district.block_instance_ids, required_block_ids))
		load_succeeded = FALSE
	if(load_succeeded)
		for(var/block_instance_id in required_block_ids)
			var/datum/district_block_instance/instance = block_instances[block_instance_id]
			if(!instance || instance.district_id != district_id || !instance.is_loaded || instance.is_loading)
				load_succeeded = FALSE
				break

	district.is_loaded = load_succeeded
	if(!load_succeeded)
		quarantine_district_unload(district, resolved_instances, "district_block_load_failed")
	district.is_loading = FALSE
	return load_succeeded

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
	if(!district || district.pending_unload_timer_id || district.is_loading || district.is_unloading \
		|| district.quarantined || district.claim_in_progress)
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
	if(district.is_loading || district.is_unloading || district.quarantined || district.claim_in_progress \
		|| is_district_occupied(district_id))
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
		if(district.is_loaded && !district.is_loading && !district.is_unloading \
			&& !district.quarantined && !district.claim_in_progress)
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
			if(!cleanup_failed_new_block_instance(districts[district_id], instance, "replay load"))
				return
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
			if(SSapartments.is_committed_district_sale(entry["owner_ckey"], entry["owner_slot_index"], district_id, block_key, slot.slot_index))
				if(persist_sale_release(slot, entry["owner_ckey"], entry["owner_slot_index"]))
					continue
				// Retain the old reservation on write failure. A tombstone still denies entry/sale; retry on next boot.
				slot.quarantined = TRUE
				districts[district_id].quarantined = TRUE
				log_runtime("District '[district_id]' could not persist recovery of sold unit [block_key]/[unit_key]; reserved and quarantined.")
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

/// Whether this owner is inside the server-owned district claim/top-up transaction boundary, including the
/// pre-publication phase where slots_by_owner deliberately has no entry yet.
/datum/controller/subsystem/districts/proc/is_owner_claim_transition_active(ckey_value, owner_slot_index)
	var/key = owner_key(ckey_value, owner_slot_index)
	return key && claim_transitions_by_owner[key]

/// Returns the exact prepared sale token for this owner, or null for no sale/another ownership-transition subtype.
/datum/controller/subsystem/districts/proc/get_owner_sale_transition(ckey_value, owner_slot_index)
	var/key = owner_key(ckey_value, owner_slot_index)
	var/datum/district_sale_transition/transition = key ? claim_transitions_by_owner[key] : null
	return istype(transition) ? transition : null

/// Complete CAS predicate for a prepared sale. It authenticates both ownership mutexes and every field commit will
/// clear; a mismatched datum is recovery evidence, never authority to release a newly changed slot.
/datum/controller/subsystem/districts/proc/sale_transition_matches_publication(datum/district_sale_transition/transition)
	SHOULD_NOT_SLEEP(TRUE)
	if(QDELETED(src) || QDELETED(transition) || !istype(transition, /datum/district_sale_transition) \
		|| transition.owner_subsystem != src || transition.phase != "sale_prepared" \
		|| transition.owner_key != owner_key(transition.owner_ckey, transition.owner_slot_index))
		return FALSE
	var/datum/district/district = transition.district
	var/datum/district_block_instance/block_instance = transition.block_instance
	var/datum/district_slot/slot = transition.slot
	var/obj/structure/apartment_mailbox/mailbox = transition.mailbox
	if(QDELETED(district) || QDELETED(block_instance) || QDELETED(slot) \
		|| (mailbox && QDELETED(mailbox)) || !transition.owner_key)
		return FALSE
	if(claim_transitions_by_owner[transition.owner_key] != transition \
		|| district.claim_in_progress != transition \
		|| districts[transition.expected_district_id] != district \
		|| district.district_id != transition.expected_district_id \
		|| block_instances[transition.expected_block_instance_id] != block_instance \
		|| block_instance.block_instance_id != transition.expected_block_instance_id \
		|| block_instance.district_id != transition.expected_district_id \
		|| blocks_by_building_number[transition.expected_district_id]?["[block_instance.building_number]"] != block_instance \
		|| !(transition.expected_block_instance_id in district.block_instance_ids) \
		|| block_instance.slots["[transition.expected_slot_index]"] != slot \
		|| slot.block_instance != block_instance || slot.slot_index != transition.expected_slot_index \
		|| get_slot_by_unit_number(transition.expected_district_id, block_instance.building_number, slot.unit_number) != slot \
		|| slot.mailbox != mailbox || slots_by_owner[transition.owner_key] != slot \
		|| ckey(slot.owner_ckey) != transition.owner_ckey \
		|| slot.owner_slot_index != transition.owner_slot_index \
		|| slot.owner_display_name != transition.owner_display_name \
		|| slot.owner_locked != transition.expected_owner_locked \
		|| district.vacant_count != transition.published_vacant_count \
		|| slot.is_loading || slot.unload_in_progress || slot.quarantined \
		|| block_instance.is_loading || district.is_loading || district.is_unloading || district.quarantined)
		return FALSE
	if(mailbox && (mailbox.owner_ckey != transition.owner_ckey || mailbox.owner_slot_index != transition.owner_slot_index))
		return FALSE
	return TRUE

/// Acquires the existing district and owner ownership mutexes without changing public ownership or vacancy.
/// The returned token is the only capability accepted by the later entitlement-delete and district-commit tail.
/datum/controller/subsystem/districts/proc/begin_sale_transition(
	ckey_value,
	owner_slot_index,
	expected_district_id,
	expected_block_instance_id,
	expected_slot_index,
)
	SHOULD_NOT_SLEEP(TRUE)
	var/normalized_ckey = ckey(ckey_value)
	var/key = owner_key(normalized_ckey, owner_slot_index)
	var/datum/district_slot/slot = key ? slots_by_owner[key] : null
	var/datum/district_block_instance/block_instance = slot?.block_instance
	var/datum/district/district = districts[expected_district_id]
	var/obj/structure/apartment_mailbox/mailbox = slot?.mailbox
	if(QDELETED(src) || !key || !expected_district_id || !expected_block_instance_id || isnull(expected_slot_index) \
		|| QDELETED(slot) || QDELETED(block_instance) || QDELETED(district) || (mailbox && QDELETED(mailbox)) \
		|| claim_transitions_by_owner[key] || district.claim_in_progress \
		|| district.district_id != expected_district_id \
		|| block_instance.block_instance_id != expected_block_instance_id \
		|| block_instance.district_id != expected_district_id \
		|| block_instances[expected_block_instance_id] != block_instance \
		|| blocks_by_building_number[expected_district_id]?["[block_instance.building_number]"] != block_instance \
		|| !(expected_block_instance_id in district.block_instance_ids) \
		|| slot.block_instance != block_instance || slot.slot_index != expected_slot_index \
		|| block_instance.slots["[expected_slot_index]"] != slot \
		|| get_slot_by_unit_number(expected_district_id, block_instance.building_number, slot.unit_number) != slot \
		|| ckey(slot.owner_ckey) != normalized_ckey || slot.owner_slot_index != owner_slot_index \
		|| (mailbox && (mailbox.owner_ckey != normalized_ckey || mailbox.owner_slot_index != owner_slot_index)) \
		|| slot.is_loading || slot.unload_in_progress || slot.quarantined \
		|| block_instance.is_loading || district.is_loading || district.is_unloading || district.quarantined)
		return null
	var/datum/district_sale_transition/transition = new(
		src,
		district,
		slot,
		key,
		normalized_ckey,
		owner_slot_index,
		slot.owner_display_name,
	)
	district.claim_in_progress = transition
	claim_transitions_by_owner[key] = transition
	if(!sale_transition_matches_publication(transition))
		quarantine_district_sale_transition(transition, APARTMENT_UNLOAD_FAILURE_AUTHORITY)
		return null
	return transition

/// Retains a mismatched token and closes both the physical slot and district until administrator recovery.
/datum/controller/subsystem/districts/proc/quarantine_district_sale_transition(datum/district_sale_transition/transition, reason)
	SHOULD_NOT_SLEEP(TRUE)
	var/datum/district/district = transition?.district
	var/datum/district_slot/slot = transition?.slot
	if(slot && !QDELETED(slot))
		slot.quarantined = TRUE
		slot.quarantine_reason ||= reason || APARTMENT_UNLOAD_FAILURE_AUTHORITY
	if(district && !QDELETED(district))
		quarantine_district_claim_transition(district, reason || APARTMENT_UNLOAD_FAILURE_AUTHORITY)

/// Releases an unchanged prepared token after entitlement deletion refused. No owner/vacancy state was changed.
/datum/controller/subsystem/districts/proc/abort_sale_transition(datum/district_sale_transition/transition)
	SHOULD_NOT_SLEEP(TRUE)
	if(!sale_transition_matches_publication(transition))
		quarantine_district_sale_transition(transition, APARTMENT_UNLOAD_FAILURE_AUTHORITY)
		return FALSE
	if(!release_claim_transition_token(transition))
		quarantine_district_sale_transition(transition, APARTMENT_UNLOAD_FAILURE_AUTHORITY)
		return FALSE
	return TRUE

/// Non-yielding district projection of the already-committed authority tombstone. Persist the removal before
/// publishing vacancy. On failure the exact token and occupied projection stay quarantined for recovery.
/datum/controller/subsystem/districts/proc/commit_sale_transition(datum/district_sale_transition/transition)
	SHOULD_NOT_SLEEP(TRUE)
	if(!sale_transition_matches_publication(transition))
		quarantine_district_sale_transition(transition, APARTMENT_UNLOAD_FAILURE_AUTHORITY)
		return FALSE
	var/key = transition.owner_key
	var/datum/district/district = transition.district
	var/datum/district_slot/slot = transition.slot
	if(!persist_sale_release(slot, transition.owner_ckey, transition.owner_slot_index))
		quarantine_district_sale_transition(transition, APARTMENT_UNLOAD_FAILURE_AUTHORITY)
		return FALSE
	slots_by_owner -= key
	slot.owner_ckey = null
	slot.owner_slot_index = null
	slot.owner_display_name = null
	slot.owner_locked = FALSE
	if(slot.mailbox)
		slot.mailbox.owner_ckey = null
		slot.mailbox.owner_slot_index = null
	district.vacant_count = transition.published_vacant_count + 1
	if(!release_claim_transition_token(transition))
		quarantine_district_sale_transition(transition, APARTMENT_UNLOAD_FAILURE_AUTHORITY)
		return FALSE
	return TRUE

/// Do not replace a sold authority until its old district projection no longer needs that recovery record.
/datum/controller/subsystem/districts/proc/sale_projection_is_absent(list/sold_authority)
	if(isnull(sold_authority?["district_id"]))
		return TRUE
	var/datum/json_database/registry = district_registries[sold_authority["district_id"]]
	if(!registry || registry.get_load_status() == JSON_DB_LOAD_INVALID)
		return FALSE
	var/list/units = registry.get_key("units")
	var/list/block_units = units?[sold_authority["block_instance_id"]]
	var/list/entry = block_units?["[sold_authority["district_slot_index"]]"]
	if(isnull(entry))
		return TRUE
	return islist(entry) && (entry["owner_ckey"] != sold_authority["owner_ckey"] || entry["owner_slot_index"] != sold_authority["owner_slot_index"])

/// Idempotent exact-owner removal, shared by the live sale and boot replay. Never mutate registry backing lists
/// before the synchronous write succeeds, and never remove a newer owner's assignment during recovery.
/datum/controller/subsystem/districts/proc/persist_sale_release(datum/district_slot/slot, expected_ckey, expected_owner_slot)
	var/datum/json_database/registry = district_registries[slot?.block_instance?.district_id]
	if(!registry || registry.get_load_status() == JSON_DB_LOAD_INVALID)
		return FALSE
	var/list/next_record = deep_copy_list(registry.get())
	var/list/units = next_record["units"]
	var/block_id = slot.block_instance.block_instance_id
	var/list/block_units = units?[block_id]
	var/list/entry = block_units?["[slot.unit_number]"]
	if(!isnull(entry))
		if(!islist(entry) || entry["owner_ckey"] != expected_ckey || entry["owner_slot_index"] != expected_owner_slot)
			return FALSE
		block_units -= "[slot.unit_number]"
		if(!length(block_units))
			units -= block_id
	var/datum/json_database_write_result/result = registry.replace_and_save(next_record)
	var/success = result.success
	qdel(result)
	return success

/// Exact structural predicate shared by entitlement finalization, completion, and private rollback.
/datum/controller/subsystem/districts/proc/claim_transition_matches_publication(datum/district_claim_transition/transition)
	if(QDELETED(src) || QDELETED(transition) || transition.owner_subsystem != src \
		|| istype(transition, /datum/district_sale_transition) \
		|| transition.phase != APARTMENT_CLAIM_PHASE_PUBLISHED)
		return FALSE
	var/datum/district/district = transition.district
	var/datum/district_block_instance/block_instance = transition.block_instance
	var/datum/district_slot/slot = transition.slot
	var/obj/structure/apartment_mailbox/mailbox = transition.mailbox
	if(QDELETED(district) || QDELETED(block_instance) || QDELETED(slot) \
		|| (mailbox && QDELETED(mailbox)) || !transition.owner_key)
		return FALSE
	if(claim_transitions_by_owner[transition.owner_key] != transition \
		|| district.claim_in_progress != transition \
		|| districts[district.district_id] != district \
		|| get_slot_by_unit_number(district.district_id, block_instance.building_number, slot.unit_number) != slot \
		|| slot.block_instance != block_instance \
		|| slot.mailbox != mailbox \
		|| slots_by_owner[transition.owner_key] != slot \
		|| slot.owner_ckey != transition.owner_ckey \
		|| slot.owner_slot_index != transition.owner_slot_index \
		|| slot.owner_display_name != transition.owner_display_name \
		|| district.vacant_count != transition.published_vacant_count)
		return FALSE
	if(mailbox \
		&& (mailbox.owner_ckey != transition.owner_ckey \
			|| mailbox.owner_slot_index != transition.owner_slot_index))
		return FALSE
	return TRUE

/// Entitlement creation may cross the otherwise-closed ownership gate only for the exact already-published claim.
/datum/controller/subsystem/districts/proc/can_finalize_claim_transition(ckey_value, owner_slot_index, list/district_identity)
	var/key = owner_key(ckey_value, owner_slot_index)
	var/datum/district_claim_transition/transition = key ? claim_transitions_by_owner[key] : null
	if(!district_identity || !claim_transition_matches_publication(transition))
		return FALSE
	return district_identity["district_id"] == transition.district.district_id \
		&& district_identity["block_instance_id"] == transition.block_instance.block_instance_id \
		&& district_identity["slot_index"] == transition.slot.slot_index

/// Clears one exact transition token. Callers must authenticate their phase/state before entering this tail.
/datum/controller/subsystem/districts/proc/release_claim_transition_token(datum/district_claim_transition/transition)
	if(!transition || QDELETED(transition) \
		|| transition.owner_subsystem != src \
		|| transition.district?.claim_in_progress != transition \
		|| claim_transitions_by_owner[transition.owner_key] != transition)
		return FALSE
	transition.district.claim_in_progress = null
	claim_transitions_by_owner -= transition.owner_key
	qdel(transition)
	return TRUE

/datum/controller/subsystem/districts/proc/quarantine_district_claim_transition(datum/district/district, reason)
	if(!district)
		return
	var/already_quarantined = district.quarantined
	district.quarantined = TRUE
	if(!district.quarantine_reason)
		district.quarantine_reason = reason
	district.is_unloading = TRUE
	if(!already_quarantined)
		log_runtime("District '[district.district_id]' quarantined during ownership transition: [district.quarantine_reason].")

/// Claims a specific, already-listed unit for an owner. The district+owner token is acquired before any mutation
/// and held across the yielding top-up. Ownership is published only after that top-up and every exact identity
/// postcondition succeed; entitlement completion or its private CAS rollback releases the token later.
/datum/controller/subsystem/districts/proc/claim_specific_unit(district_id, building_number, unit_number, ckey_value, owner_slot_index, display_name)
	var/datum/district_slot/slot = get_slot_by_unit_number(district_id, building_number, unit_number)
	var/datum/district/district = districts[district_id]
	var/normalized_ckey = ckey(ckey_value)
	var/key = owner_key(normalized_ckey, owner_slot_index)
	if(QDELETED(src) || QDELETED(slot) || QDELETED(district) || QDELETED(slot.block_instance) \
		|| (slot.mailbox && QDELETED(slot.mailbox)) || !key || slots_by_owner[key] \
		|| !isnull(slot.owner_ckey) || !isnull(slot.owner_slot_index) || !isnull(slot.owner_display_name) || slot.owner_locked \
		|| (slot.mailbox && (!isnull(slot.mailbox.owner_ckey) || !isnull(slot.mailbox.owner_slot_index))) \
		|| claim_transitions_by_owner[key] || district.claim_in_progress \
		|| slot.block_instance?.district_id != district_id \
		|| slot.is_loading || slot.unload_in_progress || slot.quarantined \
		|| slot.block_instance?.is_loading \
		|| district.is_loading || district.is_unloading || district.quarantined)
		return null
	var/datum/district_claim_transition/transition = new(src, district, slot, key, normalized_ckey, owner_slot_index, display_name)
	district.claim_in_progress = transition
	claim_transitions_by_owner[key] = transition
	cancel_pending_district_unload(district_id, "ownership claim")

	var/top_up_succeeded = maybe_top_up_district(district_id, district.vacant_count - 1)
	if(!top_up_succeeded)
		if(!release_claim_transition_token(transition))
			quarantine_district_claim_transition(district, APARTMENT_CLAIM_FAILURE_STALE)
		return null

	// Reauthenticate every mutable lookup after the yielding top-up before publishing a single ownership field.
	if(QDELETED(src) || QDELETED(transition) || QDELETED(district) || QDELETED(slot) \
		|| QDELETED(transition.block_instance) || (transition.mailbox && QDELETED(transition.mailbox)) \
		|| transition.phase != APARTMENT_CLAIM_PHASE_TOP_UP \
		|| transition.owner_subsystem != src \
		|| district.claim_in_progress != transition \
		|| claim_transitions_by_owner[key] != transition \
		|| districts[district_id] != district \
		|| get_slot_by_unit_number(district_id, building_number, unit_number) != slot \
		|| slot.block_instance != transition.block_instance \
		|| slot.mailbox != transition.mailbox \
		|| !isnull(slot.owner_ckey) || !isnull(slot.owner_slot_index) || !isnull(slot.owner_display_name) || slot.owner_locked \
		|| slots_by_owner[key] \
		|| slot.is_loading || slot.unload_in_progress || slot.quarantined \
		|| slot.block_instance?.is_loading \
		|| district.is_loading || district.is_unloading || district.quarantined \
		|| district.vacant_count < 1 \
		|| (slot.mailbox && (!isnull(slot.mailbox.owner_ckey) || !isnull(slot.mailbox.owner_slot_index))))
		quarantine_district_claim_transition(district, APARTMENT_CLAIM_FAILURE_STALE)
		return null

	slot.owner_ckey = normalized_ckey
	slot.owner_slot_index = owner_slot_index
	slot.owner_display_name = display_name
	if(slot.mailbox)
		slot.mailbox.owner_ckey = normalized_ckey
		slot.mailbox.owner_slot_index = owner_slot_index
	slots_by_owner[key] = slot
	district.vacant_count--
	transition.phase = APARTMENT_CLAIM_PHASE_PUBLISHED
	transition.published_vacant_count = district.vacant_count
	write_unit_to_registry(slot)
	return slot

/// Completes the exact published claim after entitlement commit. No ordinary public release path can clear this gate.
/datum/controller/subsystem/districts/proc/complete_claim_transition(datum/district_slot/slot, ckey_value, owner_slot_index)
	var/key = owner_key(ckey_value, owner_slot_index)
	var/datum/district_claim_transition/transition = key ? claim_transitions_by_owner[key] : null
	if(!transition || transition.slot != slot || !claim_transition_matches_publication(transition))
		quarantine_district_claim_transition(transition?.district || districts[slot?.block_instance?.district_id], APARTMENT_CLAIM_FAILURE_COMPLETION)
		return FALSE
	var/apartment_owner_key = SSapartments.owner_key(transition.owner_ckey, transition.owner_slot_index)
	var/datum/json_database/apartment_authority/database = apartment_owner_key ? SSapartments.authority_registries[apartment_owner_key] : null
	var/list/authority = database ? SSapartments.get_apartment_authority(transition.owner_ckey, transition.owner_slot_index) : null
	if(!authority \
		|| authority["owner_display_name"] != copytext_char("[transition.owner_display_name]", 1, MAX_NAME_LEN + 1) \
		|| !SSapartments.validate_apartment_unload_authority(transition.owner_ckey, transition.owner_slot_index, transition.slot))
		quarantine_district_claim_transition(transition.district, APARTMENT_CLAIM_FAILURE_COMPLETION)
		return FALSE
	var/datum/district/district = transition.district
	if(!release_claim_transition_token(transition))
		quarantine_district_claim_transition(district, APARTMENT_CLAIM_FAILURE_COMPLETION)
		return FALSE
	return TRUE

/// Entitlement-failure compensation owned by the exact claim token. It remains legal after a top-up quarantine,
/// unlike public release_slot(), but refuses to overwrite even one mismatched owner/mailbox/lookup/vacancy field.
/datum/controller/subsystem/districts/proc/rollback_claim_transition(datum/district_slot/slot, ckey_value, owner_slot_index)
	var/key = owner_key(ckey_value, owner_slot_index)
	var/datum/district_claim_transition/transition = key ? claim_transitions_by_owner[key] : null
	if(!transition || transition.slot != slot || !claim_transition_matches_publication(transition))
		quarantine_district_claim_transition(transition?.district || districts[slot?.block_instance?.district_id], APARTMENT_CLAIM_FAILURE_ROLLBACK)
		return FALSE
	var/datum/district/district = transition.district
	slots_by_owner -= key
	slot.owner_ckey = null
	slot.owner_slot_index = null
	slot.owner_display_name = null
	if(slot.mailbox)
		slot.mailbox.owner_ckey = null
		slot.mailbox.owner_slot_index = null
	district.vacant_count++
	write_unit_to_registry(slot)
	if(!release_claim_transition_token(transition))
		quarantine_district_claim_transition(district, APARTMENT_CLAIM_FAILURE_ROLLBACK)
		return FALSE
	return TRUE

/// Releases an owner's unit back to vacant - ownership only, never loadedness.
/datum/controller/subsystem/districts/proc/release_slot(ckey, owner_slot_index)
	var/key = owner_key(ckey, owner_slot_index)
	var/datum/district_slot/slot = slots_by_owner[key]
	if(!slot)
		return FALSE
	var/datum/district/district = districts[slot.block_instance?.district_id]
	if(slot.is_loading || slot.unload_in_progress || slot.quarantined \
		|| slot.block_instance?.is_loading \
		|| district?.is_loading || district?.is_unloading || district?.quarantined || district?.claim_in_progress)
		return FALSE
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
	return TRUE

/// Builds the slots_by_owner/registry lookup key for a given ckey + character slot index.
/datum/controller/subsystem/districts/proc/owner_key(ckey_value, slot_index)
	var/normalized_ckey = ckey(ckey_value)
	if(!normalized_ckey || isnull(slot_index))
		return null
	return "[normalized_ckey]::[slot_index]"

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

/// If the server-owned prospective vacancy after an in-flight claim falls below the configured floor, spawn one
/// more block before publishing the claim. The district claim token keeps this yielding boundary exclusive.
/datum/controller/subsystem/districts/proc/maybe_top_up_district(district_id, prospective_vacant_count)
	var/datum/district/district = districts[district_id]
	var/effective_vacant_count = isnull(prospective_vacant_count) ? district?.vacant_count : prospective_vacant_count
	if(!district || isnull(effective_vacant_count))
		return FALSE
	if(effective_vacant_count >= CONFIG_GET(number/district_vacancy_floor))
		return TRUE
	var/datum/district_claim_transition/transition = district.claim_in_progress
	if(!transition || QDELETED(transition) || istype(transition, /datum/district_sale_transition) \
		|| transition.owner_subsystem != src \
		|| transition.district != district \
		|| transition.phase != APARTMENT_CLAIM_PHASE_TOP_UP \
		|| claim_transitions_by_owner[transition.owner_key] != transition)
		return FALSE
	var/datum/district_block_instance/instance = spawn_block_instance(district_id)
	if(!instance)
		return FALSE
	// spawn_block_instance() loads a map and may yield. Bind its exact result only after the claim capability is
	// still current, then allow that one block through the otherwise-closed unload gate.
	if(district.claim_in_progress != transition \
		|| claim_transitions_by_owner[transition.owner_key] != transition \
		|| istype(transition, /datum/district_sale_transition) \
		|| transition.phase != APARTMENT_CLAIM_PHASE_TOP_UP \
		|| districts[district_id] != district \
		|| block_instances[instance.block_instance_id] != instance \
		|| instance.district_id != district_id)
		quarantine_district_claim_transition(district, APARTMENT_CLAIM_FAILURE_STALE)
		return FALSE
	transition.top_up_block_instance = instance
	// A block spawned while the district is currently unloaded should stay consistent - built once, then torn back down.
	if(!district.is_loaded && !unload_block_instance(instance, transition))
		return FALSE
	if(!is_claim_top_up_unload_authorized(transition, district, instance))
		quarantine_district_claim_transition(district, APARTMENT_CLAIM_FAILURE_STALE)
		return FALSE
	transition.top_up_block_instance = null
	return TRUE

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
/datum/controller/subsystem/districts/proc/register_block_instance(
	datum/district_block_instance/instance,
	list/bounds,
	list/scan_turfs,
	list/created_atoms,
	datum/apartment_living_arrival_barrier/living_only/load_window,
	list/turf/load_window_footprint,
)
	if(!islist(created_atoms))
		return FALSE
	if(!scan_turfs)
		scan_turfs = block(bounds[MAP_MINX], bounds[MAP_MINY], bounds[MAP_MINZ], bounds[MAP_MAXX], bounds[MAP_MAXY], bounds[MAP_MAXZ])
	if(!apartment_same_turf_footprint(scan_turfs, load_window_footprint) \
		|| load_window?.load_window_is_safe(load_window_footprint) != TRUE)
		return FALSE

	// Extends the block's own area across the entire reservation (margin included) - a purchased interior can be
	// wider/taller than the block's own pre-drawn room. Without this an overflowing edge lands on still-/area/space
	// turf with no owner_ckey/owning_slot, crashing link_owned_apartment_turfs().
	//
	// Once only: physical unload restores turf types and contents but never moves turfs to another area, so re-walking
	// the padded footprint - ~10k turfs for a four-storey block - on every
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

	var/list/candidates = islist(created_atoms) ? created_atoms.Copy() : list()
	if(!length(candidates))
		for(var/turf/current_turf as anything in scan_turfs)
			candidates += current_turf.contents
	else
		// Landmarks initialize immediately during map parsing, before SSatoms collects a template's created_atoms.
		// Discover only this block's self-consumed registration markers from its authenticated scan turfs; keep the
		// caller-owned created_atoms list and all out-of-bounds landmarks untouched.
		for(var/turf/current_turf as anything in scan_turfs)
			for(var/obj/effect/landmark/marker as anything in current_turf)
				if(istype(marker, /obj/effect/landmark/district_unit_rotation) || istype(marker, /obj/effect/landmark/district_unit_mirror))
					candidates |= marker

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
		// Landmarks initialize before SSatoms snapshots returns_created_atoms, so a marker discovered by the exact
		// turf scan may not yet be caller-owned cleanup evidence. Carry its identity before invoking Destroy(): if the
		// post-Destroy guard cancels deletion, failure cleanup must retain this precise torn-down root.
		created_atoms |= marker
		if(load_window.delete_exact_nonliving_target(marker, load_window_footprint) != TRUE)
			return FALSE
	if(load_window.load_window_is_safe(load_window_footprint) != TRUE)
		return FALSE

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
	return load_window.load_window_is_safe(load_window_footprint) == TRUE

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
	var/datum/district/district = districts[district_id]
	if(!definition || !district || !length(definition.block_templates) || district.quarantined)
		return null
	if(length(block_instances) >= CONFIG_GET(number/max_concurrent_district_overflow_blocks))
		return null

	var/datum/map_template/district_block/chosen_template = pick(definition.block_templates)
	var/datum/turf_reservation/district_block/reservation = SSmapping.request_turf_block_reservation(
		chosen_template.width + DISTRICT_BLOCK_MARGIN * 2,
		chosen_template.height + DISTRICT_BLOCK_MARGIN * 2,
		1,
		z_reservation = district.z_value,
		reservation_type = /datum/turf_reservation/district_block,
		turf_type_override = definition.sky_turf_type, // born already tinted, so the first paint is a near-no-op
	)
	if(!reservation)
		return null
	reservation.block_template = chosen_template

	var/previous_overflow_index = next_overflow_index[district_id] || 0
	next_overflow_index[district_id] = previous_overflow_index + 1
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
	district.block_instance_ids += block_instance_id

	if(!load_block_instance(instance))
		var/cleaned = cleanup_failed_new_block_instance(district, instance, "spawn load")
		if(cleaned && next_overflow_index[district_id] == building_number)
			next_overflow_index[district_id] = previous_overflow_index
		return null

	// Publish replay metadata only after the physical block and all runtime registrations have succeeded. This keeps
	// a failed, yielding load from ever exposing a ghost block to the queued JSON writer.
	var/datum/json_database/registry = district_registries[district_id]
	if(registry)
		var/list/blocks = registry.get_key("blocks") || list()
		blocks += list(list(
			"block_instance_id" = block_instance_id,
			"block_template" = "[chosen_template.type]",
		))
		registry.set_key("blocks", blocks)

	return instance
