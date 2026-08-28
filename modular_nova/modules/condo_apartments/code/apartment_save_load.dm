/// Every condo template load in this module goes through here instead of calling template.load() directly - resets
/// template.cached_map's own loaded_areas so a second placement of the same cached template can't reuse (or reuse
/// an already-qdel'd) area instance from wherever it was placed last. A no-op for a template without keep_cached_map.
/// skip_same_type leaves a turf untouched when the template already matches it - only safe where the caller has
/// already cleared the footprint's contents, since it also preserves that turf's runtime state.
/// Pass created_atoms to have a returns_created_atoms template hand back everything this load instantiated - saves
/// the caller re-walking the whole footprint's contents to find what the map loader already enumerated.
/proc/load_condo_template(datum/map_template/template, turf/T, centered = FALSE, skip_same_type = FALSE, list/created_atoms)
	if(template.cached_map)
		template.cached_map.loaded_areas = list()
	// Every condo-system load rewrites turfs that may already carry wallmounted fixtures in place.
	template.extra_changeturf_flags = CHANGETURF_INHERIT_MOUNTS
	template.skip_same_type_turfs = skip_same_type
	// SSatoms appends into this list rather than replacing it, and a keep_cached_map template outlives its loads, so
	// it has to start empty or every load inherits the last one's atoms.
	if(template.returns_created_atoms)
		template.created_atoms = list()
	. = template.load(T, centered = centered)
	if(created_atoms && template.returns_created_atoms)
		created_atoms += template.created_atoms
		template.created_atoms = list()

/// Thin wrapper around get_save_vars(), minus integrity/damage-state fields - placed decor and constructed turfs
/// should always reload pristine, never mid-damaged.
/proc/condo_get_save_vars(atom/target)
	var/list/save_vars = target.get_save_vars()
	save_vars -= list(
		NAMEOF(target, atom_integrity),
		NAMEOF(target, max_integrity),
		NAMEOF(target, integrity_failure),
		NAMEOF(target, damage_deflection),
		NAMEOF(target, resistance_flags),
	)
	return save_vars

/// The non-default-valued subset of target's condo_get_save_vars(), keyed by var name.
/proc/build_condo_vars_diff(atom/target)
	var/list/vars_out = list()
	// Same side effect apply_condo_atom_vars() guards against: /turf/open/get_save_vars() rewrites the live
	// initial_gas_mix to whatever air is present (map_export.dm). Here the call only builds the var allowlist,
	// so the write is preserved rather than left to bake the room's current air into the turf and into the save.
	var/is_open_turf = isopenturf(target)
	var/preserved_initial_gas_mix = is_open_turf ? target.vars["initial_gas_mix"] : null
	var/list/save_vars = condo_get_save_vars(target)
	if(is_open_turf)
		target.vars["initial_gas_mix"] = preserved_initial_gas_mix
	for(var/var_name in save_vars)
		var/current_value = target.vars[var_name]
		// initial() is unreliable for list-typed vars in DM - skip them; not meaningfully player-customizable anyway.
		if(islist(current_value))
			continue
		// Same guard the admin map-exporter applies - a smoothing object's icon_state legitimately differs from
		// initial() to reflect its neighbors.
		if(var_name == "icon_state" && target.smoothing_flags)
			continue
		if(current_value == initial(target.vars[var_name]) || !issaved(target.vars[var_name]))
			continue
		vars_out[var_name] = current_value
	return vars_out

/// Builds one entry of an apartment's "objects"/"turfs" array. offset_x/offset_y are omitted for an item captured
/// from inside a container. Recurses into the target's own contents if it's holding anything, up to
/// CONDO_CONTAINER_MAX_NESTING_DEPTH.
/datum/controller/subsystem/apartments/proc/build_condo_atom_entry(atom/target, offset_x, offset_y, depth = 0)
	var/list/entry = list(
		"type" = "[target.type]",
		"dir" = target.dir,
	)
	if(!isnull(offset_x))
		entry["offset_x"] = offset_x
		entry["offset_y"] = offset_y
	var/list/vars_out = build_condo_vars_diff(target)
	if(length(vars_out))
		entry["vars"] = vars_out

	if(isobj(target) && depth < CONDO_CONTAINER_MAX_NESTING_DEPTH)
		var/obj/target_obj = target
		if(length(target_obj.contents))
			var/list/contents_result = build_condo_container_contents(target_obj, depth + 1)
			if(length(contents_result[1]))
				entry["contents"] = contents_result[1]
			if(contents_result[2])
				entry["contents_truncated"] = TRUE // transient - stripped at every enclosing level
	return entry

/// Whether `thing` is a district block's own permanent architecture (a unit door or mailbox) - it shares tiles
/// with interior footprints by design but is never interior content: never saved, never rotated, never cleared.
/proc/is_district_block_architecture(obj/thing)
	return istype(thing, /obj/machinery/door/airlock/district_slot) 		|| istype(thing, /obj/structure/apartment_mailbox) 		|| istype(thing, /obj/structure/fans/tiny/invisible)

/// Whether `thing` is safe to persist inside an apartment save - excludes command-unique items, contraband,
/// holograms, and block-owned permanent architecture.
/proc/condo_safe_to_persist(obj/thing)
	if(thing.flags_1 & HOLOGRAM_1)
		return FALSE
	if(is_district_block_architecture(thing))
		return FALSE
	// Template-placed, so it can neither be lost nor duplicated by a reload - but unlike block architecture it
	// is interior content, and still rotates with the unit.
	if(istype(thing, /obj/structure/apartment_panel))
		return FALSE
	if(is_type_in_list(thing, SScondos.item_blacklist))
		return FALSE
	if(HAS_TRAIT(thing, TRAIT_CONTRABAND))
		return FALSE
	return TRUE

/// Content capture for any object currently holding something, recursing via build_condo_atom_entry() bounded by
/// CONDO_CONTAINER_MAX_NESTING_DEPTH. Returns list(entries, was_truncated).
/datum/controller/subsystem/apartments/proc/build_condo_container_contents(obj/container, depth)
	var/list/contents_out = list()
	var/truncated = FALSE
	for(var/obj/contained as anything in container.contents)
		if(!condo_safe_to_persist(contained))
			continue
		if(length(contents_out) >= CONDO_CONTAINER_CONTENTS_CAP)
			truncated = TRUE
			break
		var/list/contained_entry = build_condo_atom_entry(contained, null, null, depth)
		if(contained_entry["contents_truncated"])
			truncated = TRUE
			contained_entry -= "contents_truncated"
		contents_out += list(contained_entry)
	return list(contents_out, truncated)

/// Resolves bottom_left, width, height, loaded template, and a flat turf list for either container kind - a
/// legacy /datum/turf_reservation/condo or a district /datum/district_slot. Null if not currently loaded.
/datum/controller/subsystem/apartments/proc/resolve_apartment_bounds(container)
	if(istype(container, /datum/district_slot))
		var/datum/district_slot/slot = container
		if(!slot.bottom_left || !slot.loaded_template)
			return null
		return list(
			APARTMENT_BOUNDS_BOTTOM_LEFT = slot.bottom_left,
			APARTMENT_BOUNDS_WIDTH = slot.loaded_template.width,
			APARTMENT_BOUNDS_HEIGHT = slot.loaded_template.height,
			APARTMENT_BOUNDS_TEMPLATE = slot.loaded_template,
			APARTMENT_BOUNDS_TURFS = slot.footprint_turfs,
		)
	var/datum/turf_reservation/condo/reservation = container
	var/turf/bottom_left = reservation?.bottom_left_turfs?[1]
	if(!bottom_left)
		return null
	return list(
		APARTMENT_BOUNDS_BOTTOM_LEFT = bottom_left,
		APARTMENT_BOUNDS_WIDTH = reservation.width,
		APARTMENT_BOUNDS_HEIGHT = reservation.height,
		APARTMENT_BOUNDS_TEMPLATE = reservation.condo_template,
		APARTMENT_BOUNDS_TURFS = reservation.reserved_turfs,
	)

/// This container's footprint turfs, without building a full bounds list - both container kinds already keep this
/// list cached, so callers that only walk turfs (the live object cap, which runs on every arrival in an apartment)
/// shouldn't pay to allocate the other four fields.
/datum/controller/subsystem/apartments/proc/get_apartment_turfs(container)
	if(istype(container, /datum/district_slot))
		var/datum/district_slot/slot = container
		return (slot.bottom_left && slot.loaded_template) ? slot.footprint_turfs : null
	var/datum/turf_reservation/condo/reservation = container
	return reservation?.bottom_left_turfs?[1] ? reservation.reserved_turfs : null

/// This container's bottom-left origin turf, without building a full bounds list. Null if it isn't loaded.
/datum/controller/subsystem/apartments/proc/get_apartment_bottom_left(container)
	if(istype(container, /datum/district_slot))
		var/datum/district_slot/slot = container
		return (slot.bottom_left && slot.loaded_template) ? slot.bottom_left : null
	var/datum/turf_reservation/condo/reservation = container
	return reservation?.bottom_left_turfs?[1]

/// Recomputes a district slot's cached footprint_turfs from its current bottom_left/loaded_template - called
/// wherever either of those changes, so resolve_apartment_bounds() never has to reallocate the list itself.
/datum/controller/subsystem/apartments/proc/refresh_slot_footprint_turfs(datum/district_slot/slot)
	if(!slot.bottom_left || !slot.loaded_template)
		slot.footprint_turfs = null
		return
	slot.footprint_turfs = block(
		slot.bottom_left,
		locate(slot.bottom_left.x + slot.loaded_template.width - 1, slot.bottom_left.y + slot.loaded_template.height - 1, slot.bottom_left.z),
	)

/// Scans a reservation's contents for every persistable object and condo_constructible turf (row-major order),
/// saves up to CONDO_APARTMENT_OBJECT_CAP objects, and notifies notify_mob if anything was dropped for exceeding it.
/datum/controller/subsystem/apartments/proc/snapshot_and_save_apartment(ckey, slot_index, container, mob/notify_mob)
	var/list/record = get_apartment_record(ckey, slot_index)
	if(!record || !container)
		return

	var/list/bounds = resolve_apartment_bounds(container)
	if(!bounds)
		return
	var/turf/bottom_left = bounds[APARTMENT_BOUNDS_BOTTOM_LEFT]

	var/list/saved_objects = list()
	var/list/saved_turfs = list()
	var/truncated = FALSE

	for(var/y_offset in 0 to bounds[APARTMENT_BOUNDS_HEIGHT] - 1)
		for(var/x_offset in 0 to bounds[APARTMENT_BOUNDS_WIDTH] - 1)
			var/turf/current_turf = locate(bottom_left.x + x_offset, bottom_left.y + y_offset, bottom_left.z)
			if(!current_turf)
				continue

			if(current_turf.condo_constructible)
				saved_turfs += list(build_condo_atom_entry(current_turf, x_offset, y_offset))

			// /obj-typed, not /atom/movable - mobs are a sibling branch, structurally never considered here.
			for(var/obj/placed as anything in current_turf)
				if(!condo_safe_to_persist(placed))
					continue
				// A multi-tile object enumerates in the .contents of every turf its bounds overlap - only capture
				// it once, from its actual .loc turf.
				if(is_multi_tile_object(placed) && placed.loc != current_turf)
					continue

				// Cap check before the (potentially recursive) entry build, not after - an object past the cap
				// shouldn't pay for its own contents to be walked just to be thrown away.
				if(length(saved_objects) >= CONDO_APARTMENT_OBJECT_CAP)
					truncated = TRUE
					continue

				// Every object that passes condo_safe_to_persist() is captured unconditionally - no baseline diff.
				var/list/current_entry = build_condo_atom_entry(placed, x_offset, y_offset)
				if(current_entry["contents_truncated"])
					truncated = TRUE
				current_entry -= "contents_truncated"
				saved_objects += list(current_entry)

	if(truncated && notify_mob)
		to_chat(notify_mob, span_warning("Your apartment has more than [CONDO_APARTMENT_OBJECT_CAP] placeable items in it - some were not saved."))

	record["objects"] = saved_objects
	record["turfs"] = saved_turfs

	var/area/misc/condo/unit_area = get_area(bottom_left)
	var/list/environment_data = istype(unit_area) ? unit_area.environment?.serialize() : null
	if(environment_data)
		record[APARTMENT_RECORD_ENVIRONMENT] = environment_data
	else
		record -= APARTMENT_RECORD_ENVIRONMENT
	record["contents_version"] = (record["contents_version"] || 0) + 1
	record["last_saved_at"] = time2text(world.realtime, "YYYY-MM-DD hh:mm:ss")
	record["last_saved_round_id"] = GLOB.round_id
	save_apartment_record(ckey, slot_index, record)
	log_game("Apartment ([ckey]::[slot_index]) saved: [length(saved_objects)] object(s), [length(saved_turfs)] turf(s).")

/// Called when an owned apartment's area empties out. A legacy floating reservation is always saved *and*
/// released regardless of force_unload. A district slot is always saved, but only reverted to the vacant shell if
/// force_unload is explicitly TRUE - an ordinary exit leaves it loaded/furnished indefinitely.
/datum/controller/subsystem/apartments/proc/reset_owned_apartment(area/misc/condo/current_area, atom/movable/gone, force_unload = FALSE)
	var/ckey = current_area.owner_ckey
	var/slot_index = current_area.owner_slot_index
	log_game("[gone] has left owned apartment ([ckey]::[slot_index])")
	current_area.eject_blacklisted_items(get_turf(gone) || get_turf(current_area))
	if(current_area.owning_slot)
		snapshot_and_save_apartment(ckey, slot_index, current_area.owning_slot, gone)
		if(force_unload)
			unload_slot_apartment(current_area.owning_slot)
		return
	snapshot_and_save_apartment(ckey, slot_index, current_area.reservation, gone)
	release_apartment_reservation(ckey, slot_index)

/// Releases a loaded apartment's turf reservation and removes its bookkeeping entry. Assumes it's already saved.
/datum/controller/subsystem/apartments/proc/release_apartment_reservation(ckey, slot_index)
	var/key = owner_key(ckey, slot_index)
	var/datum/turf_reservation/condo/reservation = key ? active_owned_apartments[key] : null
	if(!reservation)
		return
	active_owned_apartments -= key
	unregister_condo_cap_signals(reservation.reserved_turfs) // before the reservation's turf list is gone
	QDEL_NULL(reservation)

/// Ensures an apartment is reserved and loaded (reusing an already-active reservation if there is one), and
/// returns its landing turf. Null on any failure - callers must treat that as expected and fall back gracefully.
/datum/controller/subsystem/apartments/proc/prepare_apartment_reservation(ckey, slot_index)
	// District-based owners have a fixed physical slot instead - a pure no-op for legacy owners.
	var/datum/district_slot/assigned_slot = SSdistricts.get_slot_for_owner(ckey, slot_index)
	if(assigned_slot)
		return ensure_slot_loaded(assigned_slot)

	var/key = owner_key(ckey, slot_index)
	if(!key)
		return null

	var/datum/turf_reservation/condo/existing = active_owned_apartments[key]
	if(existing)
		return get_apartment_landing_turf(existing)

	// our_template.load() below yields, so a second concurrent call for the same owner waits here instead of
	// reloading the same footprint a second time.
	if(reservations_loading[key])
		UNTIL(!reservations_loading[key])
		existing = active_owned_apartments[key]
		return existing ? get_apartment_landing_turf(existing) : null
	reservations_loading[key] = TRUE

	var/list/record = get_apartment_record(ckey, slot_index)
	if(!record)
		reservations_loading -= key
		return null

	var/datum/map_template/condo/our_template = SScondos.condo_templates[record["template_key"]]
	if(!our_template)
		log_game("Apartment ([key]) references missing template '[record["template_key"]]'.")
		reservations_loading -= key
		return null

	if(length(active_owned_apartments) >= CONFIG_GET(number/max_concurrent_apartment_reservations))
		reservations_loading -= key
		return null

	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(
		our_template.width,
		our_template.height,
		1,
		reservation_type = /datum/turf_reservation/condo,
	)
	if(!reservation)
		reservations_loading -= key
		return null

	var/turf/bottom_left = reservation.bottom_left_turfs[1]
	if(!bottom_left)
		qdel(reservation)
		reservations_loading -= key
		return null

	load_condo_template(our_template, bottom_left)
	reservation.condo_template = our_template

	link_owned_apartment_turfs(reservation, record)

	// On the very first load (contents_version still 0), leave the template's own furniture/turfs as loaded -
	// there's nothing in the save to reconcile against yet.
	if(record["contents_version"])
		clear_template_placed_objects(reservation)
		restore_apartment_turfs(reservation, record)
		restore_apartment_objects(reservation, record)

	// Spawned once, after clear/restore have run - clear_template_placed_objects() would delete this too otherwise.
	var/turf/mailbox_turf = get_apartment_mailbox_turf(reservation)
	if(mailbox_turf)
		reservation.mailbox = new /obj/structure/apartment_mailbox(mailbox_turf)
		reservation.mailbox.owner_ckey = record["owner_ckey"]
		reservation.mailbox.owner_slot_index = record["owner_slot_index"]

	register_condo_cap_signals(reservation.reserved_turfs)
	apply_apartment_environment(reservation, record)

	active_owned_apartments[key] = reservation
	reservations_loading -= key
	return get_apartment_landing_turf(reservation)

/// Rotates a local (lx, ly) offset within a width x height footprint by `rotation` degrees clockwise, then (if
/// mirrored) flips the result horizontally - rotate first, mirror after, since the two don't commute. 90/270 are
/// only ever reached with width == height.
/datum/controller/subsystem/apartments/proc/rotate_local_offset(lx, ly, width, height, rotation, mirrored = FALSE)
	var/list/rotated
	switch(rotation)
		if(90)
			rotated = list(ly, width - 1 - lx)
		if(180)
			rotated = list(width - 1 - lx, height - 1 - ly)
		if(270)
			rotated = list(height - 1 - ly, lx)
		else
			rotated = list(lx, ly)
	if(mirrored)
		rotated[1] = width - 1 - rotated[1]
	return rotated

/// The dir-angle counterpart to the lx flip in rotate_local_offset() - a horizontal mirror leaves north/south
/// alone but swaps east/west (dir2angle() is north-zero, clockwise-increasing, so angle -> 360-angle).
/datum/controller/subsystem/apartments/proc/mirror_dir_angle(angle)
	return (360 - angle) % 360

/// Whether `container` wants its interior mirrored - FALSE for anything that isn't a district slot.
/datum/controller/subsystem/apartments/proc/get_slot_mirrored(container)
	var/datum/district_slot/slot = container
	return istype(slot) ? slot.mirrored : FALSE

/// The clockwise rotation (0/90/180/270) needed to turn `loaded_template`'s own authored entrance-facing into
/// `slot`'s actual entrance_dir. 90/270 need width == height (clamped to 0 otherwise); 180 applies to any
/// rectangle. Always 0 for a non-district container.
/datum/controller/subsystem/apartments/proc/get_slot_rotation(datum/district_slot/slot, datum/map_template/condo/loaded_template)
	if(!istype(slot) || !loaded_template)
		return 0
	var/rotation = dir2angle(slot.entrance_dir) - dir2angle(loaded_template.default_entrance_dir)
	rotation = ((rotation % 360) + 360) % 360
	if((rotation == 90 || rotation == 270) && loaded_template.width != loaded_template.height)
		return 0
	return rotation

/// Atmos-adjacency pre-pass severing each turf's links and pulling it out of active processing, so a batch of
/// ChangeTurf() calls can't leave a stale reference on a neighbor (a process_cell() crash on a later SSair tick).
/// Pass exactly the turfs about to be replaced and nothing more: each replacement's own re-initialization
/// mutually re-links it with every neighbor, but a severed turf that never gets replaced has nothing to restore
/// its adjacency and stays an atmos orphan.
/// Drops the signals a turf type registers on *itself* in Initialize(). Turfs keep their registrations across
/// ChangeTurf() by design, so a turf about to be replaced hands a dangling self-registration to its successor and
/// the next type to re-register warns about overriding it. Only ever pass turfs that are genuinely being replaced -
/// one that survives (a skip_same_type reload) still needs its own registration.
/proc/condo_clear_turf_self_registrations(list/turf/turfs)
	for(var/turf/current_turf as anything in turfs)
		if(!current_turf._listen_lookup)
			continue
		current_turf.UnregisterSignal(current_turf, CONDO_TURF_SELF_REGISTERED_SIGNALS)

/proc/condo_atmos_prepass(list/turf/turfs)
	// Deliberately no CHECK_TICK - rotate_loaded_interior() relies on staying synchronous between evacuating the
	// footprint and finishing the transform, and this loop is cheap list bookkeeping even at block scale.
	for(var/turf/pending_turf as anything in turfs)
		// remove_from_active() opens with active_turfs -= T, a linear scan of a list that peaks in the thousands
		// during a district boot, and the overwhelming majority of a block's footprint is neither excited nor
		// grouped - nor even open. Same guard /turf/open/ChangeTurf() already applies before calling this.
		if(isopenturf(pending_turf))
			var/turf/open/open_turf = pending_turf
			if(open_turf.excited || open_turf.excited_group)
				SSair.remove_from_active(open_turf)
		// Deliberately NOT removing from SSair.adjacent_rebuild. That's another linear scan, and it's redundant:
		// CALCULATE_ADJACENT_TURFS() is a plain assoc write, so every caller reaching here - condo_bulk_convert_turfs()
		// directly, a template load via AfterChange() - overwrites the entry moments later anyway. An entry that does
		// survive costs one extra immediate_calculate_adjacent_turfs(), which recomputes from current state.
		for(var/turf/neighbor_turf as anything in pending_turf.atmos_adjacent_turfs)
			neighbor_turf.atmos_adjacent_turfs?.Remove(pending_turf)
		pending_turf.atmos_adjacent_turfs?.Cut()

/// Converts a region to one uniform turf type, doing once what ChangeTurf() would otherwise repeat per turf: a
/// single atmos pre-pass, a single perimeter smooth requeue, and no per-turf AfterChange() tail. Only turfs whose
/// type actually differs are touched. Returns how many were converted.
/proc/condo_bulk_convert_turfs(list/turf/turfs, turf/path, adjacency_state = NORMAL_TURF, allow_yield = TRUE)
	var/list/to_convert = list()
	for(var/turf/current_turf as anything in turfs)
		if(CONDO_TURF_NEEDS_CONVERT(current_turf, path))
			to_convert += current_turf
	if(!length(to_convert))
		return 0

	condo_atmos_prepass(to_convert)
	condo_clear_turf_self_registrations(to_convert)

	// Bounds are tracked per z: one batch can span several floors of a district block, and each floor needs its own
	// perimeter pass. Values are list(min_x, min_y, max_x, max_y).
	var/list/bounds_by_z = list()

	for(var/turf/current_turf as anything in to_convert)
		var/z_key = "[current_turf.z]"
		var/list/z_bounds = bounds_by_z[z_key]
		if(z_bounds)
			z_bounds[1] = min(z_bounds[1], current_turf.x)
			z_bounds[2] = min(z_bounds[2], current_turf.y)
			z_bounds[3] = max(z_bounds[3], current_turf.x)
			z_bounds[4] = max(z_bounds[4], current_turf.y)
		else
			bounds_by_z[z_key] = list(current_turf.x, current_turf.y, current_turf.x, current_turf.y)
		var/turf/converted = current_turf.ChangeTurf(path, path, CHANGETURF_IGNORE_AIR | CHANGETURF_DEFER_CHANGE | CHANGETURF_DEFER_SMOOTH)
		// ChangeTurf() hands back null when it bails, and a null key in SSair.adjacent_rebuild takes
		// process_adjacent_rebuild() down with it.
		if(!converted)
			continue
		// CHANGETURF_DEFER_CHANGE skipped AfterChange(), so queue the adjacency rebuild it would have done.
		CALCULATE_ADJACENT_TURFS(converted, adjacency_state)
		if(allow_yield)
			CHECK_TICK

	for(var/z_key in bounds_by_z)
		var/list/z_bounds = bounds_by_z[z_key]
		condo_requeue_perimeter_smoothing(z_bounds[1], z_bounds[2], z_bounds[3], z_bounds[4], text2num(z_key))
	return length(to_convert)

/// Replaces the per-turf orange(1) sweep CHANGETURF_DEFER_SMOOTH suppresses. The converted region is uniform, so
/// only its own edge and the ring just outside it can have a smoothing state that just went stale.
/proc/condo_requeue_perimeter_smoothing(min_x, min_y, max_x, max_y, z_level)
	var/turf/ring_min = locate(max(1, min_x - 1), max(1, min_y - 1), z_level)
	var/turf/ring_max = locate(min(world.maxx, max_x + 1), min(world.maxy, max_y + 1), z_level)
	if(!ring_min || !ring_max)
		return
	for(var/turf/edge_turf as anything in block(ring_min, ring_max))
		if(edge_turf.x > min_x && edge_turf.x < max_x && edge_turf.y > min_y && edge_turf.y < max_y)
			continue
		if(edge_turf.smoothing_flags & USES_SMOOTHING)
			QUEUE_SMOOTH(edge_turf)
		for(var/atom/movable/movable_to_smooth as anything in edge_turf)
			if(movable_to_smooth.smoothing_flags & USES_SMOOTHING)
				QUEUE_SMOOTH(movable_to_smooth)

/// Re-derives each turf's baseturf stack from its own type. A template load passes null for new_baseturfs, so the
/// replacement inherits the *previous* turf's stack - a floor placed onto district sky ends up with sky as its
/// baseturf, and one crowbar drops straight through to open air instead of plating.
/proc/condo_rederive_baseturfs(list/turf/turfs)
	for(var/turf/current_turf as anything in turfs)
		var/own_baseturf = initial(current_turf.baseturfs)
		// initial() is unreliable for list-typed vars in DM, and a self-referential stack is already correct.
		if(!own_baseturf || islist(own_baseturf) || current_turf.baseturfs == own_baseturf)
			continue
		if(islist(current_turf.baseturfs))
			// Already an assembled stack topped by what this type wants - a reload that skipped this turf.
			var/list/existing_stack = current_turf.baseturfs
			if(existing_stack[length(existing_stack)] == own_baseturf)
				continue
		current_turf.assemble_baseturfs(own_baseturf)

/// Gives a lighting object to any turf in `turfs` that should have one and doesn't, and reports what it found.
///
/// A turf with no lighting object reports get_lumcount() == 1 - fully lit - so a room missing them renders flat and
/// bright and its own wall fixtures look like they do nothing at all. Both ChangeTurf() and initTemplateBounds()'s
/// setup_static_lighting_if_needed() are supposed to cover this already, so anything repaired here is a real bug
/// rather than routine upkeep; the log line is the diagnosis. Deliberately not lighting_build_overlay(), which qdels
/// and rebuilds unconditionally - this only touches turfs that have nothing.
/proc/condo_repair_missing_lighting(list/turf/turfs, description)
	if(!SSlighting.initialized)
		return 0
	var/repaired = 0
	var/already_lit = 0
	var/space_lit_turfs = 0
	var/unlit_area_turfs = 0
	for(var/turf/current_turf as anything in turfs)
		if(current_turf.space_lit)
			space_lit_turfs++
			continue
		if(current_turf.lighting_object)
			already_lit++
			continue
		var/area/current_area = current_turf.loc
		if(!current_area?.static_lighting)
			unlit_area_turfs++
			continue
		new /atom/movable/lighting_object(null, current_turf)
		repaired++
	// Logged every time, not just on a repair: a zero here rules the lighting *objects* out and points at light
	// sources or plane offsets instead, which is worth as much as a non-zero.
	var/turf/sample = length(turfs) ? turfs[1] : null
	log_game("Condo lighting: [description] - built [repaired], had [already_lit], space-lit [space_lit_turfs], non-static area [unlit_area_turfs]; plane offset [sample ? GET_Z_PLANE_OFFSET(sample.z) : "?"]/[SSmapping.max_plane_offset].")
	return repaired

/// Hands a freshly loaded apartment its saved lighting/breaker/climate state and puts the unit into it.
/// Everything downstream short-circuits at its own default, so an owner who has never touched their panel
/// pays for one get_area() and a datum allocation.
/datum/controller/subsystem/apartments/proc/apply_apartment_environment(container, list/record)
	var/turf/bottom_left = get_apartment_bottom_left(container)
	if(!bottom_left)
		return
	var/area/misc/condo/unit_area = get_area(bottom_left)
	if(!istype(unit_area))
		return
	if(!unit_area.environment)
		unit_area.environment = new /datum/apartment_environment(container, unit_area)
	var/datum/apartment_environment/environment = unit_area.environment
	environment.container = container
	environment.deserialize(record[APARTMENT_RECORD_ENVIRONMENT])
	environment.apply_all()

/// Rotates the freshly-template-loaded baseline furniture/turfs to match slot.entrance_dir - called immediately
/// after our_template.load() returns, strictly before any saved content is restored on top, so saved offsets are
/// always expressed in the post-rotation coordinate space and never get rotated twice.
/datum/controller/subsystem/apartments/proc/rotate_loaded_interior(datum/district_slot/slot, list/bounds, datum/map_template/condo/loaded_template)
	var/rotation = get_slot_rotation(slot, loaded_template)
	var/mirrored = get_slot_mirrored(slot)
	if(!rotation && !mirrored)
		// get_slot_rotation() also nets to 0 for a genuine match - only log when a rotation was wanted but blocked.
		var/raw_rotation = ((dir2angle(slot.entrance_dir) - dir2angle(loaded_template.default_entrance_dir)) % 360 + 360) % 360
		if(raw_rotation && loaded_template.width != loaded_template.height)
			log_game("District unit ([slot.block_instance.district_id] Unit [slot.unit_number]) wants a rotated entrance (entrance dir [dir2text(slot.entrance_dir)]) but its template '[loaded_template.name]' isn't square ([loaded_template.width]x[loaded_template.height]) and the needed [raw_rotation]-degree turn isn't 180 - rotation skipped.")
		return

	var/width = loaded_template.width
	var/height = loaded_template.height
	var/turf/bottom_left = locate(bounds[MAP_MINX], bounds[MAP_MINY], bounds[MAP_MINZ])
	var/turf/top_right = locate(bounds[MAP_MAXX], bounds[MAP_MAXY], bounds[MAP_MAXZ])

	// Snapshot before mutating anything - a 90/270 rotation permutes the same footprint in place, so writing
	// straight into the grid while still reading from it would clobber not-yet-read source data. Mobs are
	// excluded (the footprint was already evacuated, and this proc doesn't yield).
	var/list/turf_snapshot = list()
	var/list/movable_snapshot = list()
	for(var/turf/source_turf as anything in block(bottom_left, top_right))
		var/lx = source_turf.x - bottom_left.x
		var/ly = source_turf.y - bottom_left.y
		turf_snapshot["[lx],[ly]"] = list(source_turf.type, source_turf.dir)
		for(var/atom/movable/placed as anything in source_turf)
			if(ismob(placed) || is_district_block_architecture(placed))
				continue
			movable_snapshot += list(list(placed, lx, ly, placed.dir))

	// Resolve every destination's post-rotation type/dir first, so the atmos prepass severs exactly the turfs
	// that will actually be replaced - one already showing its post-rotation type keeps its air, adjacency, and
	// mounts untouched (a large win for mirrored/180 layouts with symmetric geometry).
	var/list/pending_turf_changes = list() // destination turf -> list(type, dir)
	for(var/lx in 0 to width - 1)
		for(var/ly in 0 to height - 1)
			var/list/source = turf_snapshot["[lx],[ly]"]
			if(!source)
				continue
			var/list/rotated_offset = rotate_local_offset(lx, ly, width, height, rotation, mirrored)
			pending_turf_changes[locate(bottom_left.x + rotated_offset[1], bottom_left.y + rotated_offset[2], bottom_left.z)] = source

	var/list/turfs_to_replace = list()
	for(var/turf/destination_turf as anything in pending_turf_changes)
		if(destination_turf.type != pending_turf_changes[destination_turf][1])
			turfs_to_replace += destination_turf
	condo_atmos_prepass(turfs_to_replace)
	condo_clear_turf_self_registrations(turfs_to_replace)

	for(var/turf/destination_turf as anything in pending_turf_changes)
		var/list/source = pending_turf_changes[destination_turf]
		var/turf/new_turf = destination_turf
		if(destination_turf.type != source[1])
			// CHANGETURF_INHERIT_MOUNTS: atom_mounted's on_turf_changing() drops anything mounted to a turf the
			// instant it ChangeTurf()s, independent of the TRAIT_LIGHTING_DEBUGGED suppression below (which only
			// covers on_move() for the movables this proc forceMove()s).
			new_turf = destination_turf.ChangeTurf(source[1], flags = CHANGETURF_INHERIT_AIR | CHANGETURF_INHERIT_MOUNTS)
		var/source_angle = (rotation + dir2angle(source[2])) % 360
		if(mirrored)
			source_angle = mirror_dir_angle(source_angle)
		new_turf.setDir(angle2dir(source_angle))

	for(var/list/entry as anything in movable_snapshot)
		var/atom/movable/placed = entry[1]
		if(QDELETED(placed))
			continue
		var/list/rotated_offset = rotate_local_offset(entry[2], entry[3], width, height, rotation, mirrored)
		var/turf/destination_turf = locate(bottom_left.x + rotated_offset[1], bottom_left.y + rotated_offset[2], bottom_left.z)
		// atom_mounted deconstructs its parent on any move/dir change unless TRAIT_LIGHTING_DEBUGGED is set -
		// otherwise indistinguishable from a player yanking a fixture off the wall. Suppresses only that: types
		// that recompute their own dir-dependent offsets (large paintings) must still do so, and their setDir()
		// runs after the pixel write below and overwrites it.
		ADD_TRAIT(placed, TRAIT_LIGHTING_DEBUGGED, CONDO_ROTATION_TRAIT_SOURCE)
		placed.forceMove(destination_turf)
		// A wallmounted object's pixel_x/pixel_y pushes its sprite flush against the wall it's mounted on -
		// setDir() alone doesn't touch this, so it needs the same rotate-then-mirror transform as position.
		var/rotated_pixel_x = placed.pixel_x
		var/rotated_pixel_y = placed.pixel_y
		switch(rotation)
			if(90)
				rotated_pixel_x = placed.pixel_y
				rotated_pixel_y = -placed.pixel_x
			if(180)
				rotated_pixel_x = -placed.pixel_x
				rotated_pixel_y = -placed.pixel_y
			if(270)
				rotated_pixel_x = -placed.pixel_y
				rotated_pixel_y = placed.pixel_x
		if(mirrored)
			rotated_pixel_x = -rotated_pixel_x
		placed.pixel_x = rotated_pixel_x
		placed.pixel_y = rotated_pixel_y
		var/entry_angle = (rotation + dir2angle(entry[4])) % 360
		if(mirrored)
			entry_angle = mirror_dir_angle(entry_angle)
		placed.setDir(angle2dir(entry_angle))
		REMOVE_TRAIT(placed, TRAIT_LIGHTING_DEBUGGED, CONDO_ROTATION_TRAIT_SOURCE)

/// Solves the bottom-left turf to pass to template.load(..., centered = FALSE) so the template's own landing tile
/// ends up exactly on `slot`'s front door - the boundary tile, coincident with the door, not one step in from it.
/// Null if the slot has no front door right now or the solved turf is out of bounds.
/datum/controller/subsystem/apartments/proc/solve_interior_bottom_left(datum/district_slot/slot, datum/map_template/condo/template)
	var/turf/door_turf = get_turf(slot.front_door)
	if(!door_turf)
		return null
	var/rotation = get_slot_rotation(slot, template)
	var/list/rotated_offset = rotate_local_offset(template.landing_zone_x_offset || 0, template.landing_zone_y_offset || 0, template.width, template.height, rotation, get_slot_mirrored(slot))
	return locate(
		door_turf.x - rotated_offset[1],
		door_turf.y - rotated_offset[2],
		door_turf.z,
	)

/// Clears the apartment_entrance marker (if any) out of a freshly-loaded template's footprint.
/datum/controller/subsystem/apartments/proc/consume_entrance_marker(list/bounds)
	if(!bounds)
		return
	var/turf/bottom_left = locate(bounds[MAP_MINX], bounds[MAP_MINY], bounds[MAP_MINZ])
	var/turf/top_right = locate(bounds[MAP_MAXX], bounds[MAP_MAXY], bounds[MAP_MAXZ])
	for(var/obj/effect/landmark/apartment_entrance/marker in block(bottom_left, top_right))
		qdel(marker)

/// District-based counterpart to prepare_apartment_reservation()'s floating-reservation body - every entry point
/// for a district apartment converges here. Idempotent, and null if the slot has no owner, no front door right
/// now, or its saved template no longer resolves.
/datum/controller/subsystem/apartments/proc/ensure_slot_loaded(datum/district_slot/slot)
	// A second trigger landing while a first load is mid-flight is a real race - our_template.load() yields, and
	// the base airlock's own re-entrancy guard doesn't cover this proc.
	if(slot.is_loading)
		UNTIL(!slot.is_loading)
	if(slot.is_loaded)
		return get_apartment_landing_turf(slot)
	if(!slot.owner_ckey)
		return null
	slot.is_loading = TRUE

	// A district slot's own door(s) only physically exist once its district is loaded.
	if(!SSdistricts.ensure_district_loaded(slot.block_instance.district_id))
		slot.is_loading = FALSE
		return null

	var/list/record = get_apartment_record(slot.owner_ckey, slot.owner_slot_index)
	if(!record)
		slot.is_loading = FALSE
		return null

	var/datum/map_template/condo/our_template = SScondos.condo_templates[record["template_key"]]
	if(!our_template)
		log_game("District unit ([slot.block_instance.district_id] Unit [slot.unit_number]) references missing template '[record["template_key"]]'.")
		slot.is_loading = FALSE
		return null
	log_game("District unit ([slot.block_instance.district_id] Unit [slot.unit_number]) loading owned template '[our_template.name]' (record template_key '[record["template_key"]]', contents_version [record["contents_version"]]).")

	var/turf/bottom_left_turf = solve_interior_bottom_left(slot, our_template)
	if(!bottom_left_turf)
		slot.is_loading = FALSE
		return null

	// /turf/proc/empty() force-qdel()s anything standing on a turf except dead observers/landmarks/docking ports -
	// evacuate before loading, or a living mob wandering onto this footprint would be permanently deleted.
	var/list/incoming_footprint = predicted_footprint_at(bottom_left_turf, our_template)
	evacuate_reservation_occupants(incoming_footprint)
	condo_clear_turf_self_registrations(incoming_footprint)

	var/list/load_bounds = load_condo_template(our_template, bottom_left_turf, centered = FALSE)
	if(!load_bounds)
		slot.is_loading = FALSE
		return null
	slot.bottom_left = locate(load_bounds[MAP_MINX], load_bounds[MAP_MINY], load_bounds[MAP_MINZ])
	slot.loaded_template = our_template
	refresh_slot_footprint_turfs(slot)
	consume_entrance_marker(load_bounds)

	// Rotate the template's own baseline content before any saved content is restored on top - see
	// rotate_loaded_interior()'s own doc comment.
	rotate_loaded_interior(slot, load_bounds, our_template)

	link_owned_apartment_turfs(slot, record)

	if(record["contents_version"])
		clear_template_placed_objects(slot)
		restore_apartment_turfs(slot, record)
		restore_apartment_objects(slot, record)

	// Last, so it covers whatever rotation and the restore passes left behind.
	condo_rederive_baseturfs(slot.footprint_turfs)
	condo_repair_missing_lighting(slot.footprint_turfs, "unit [slot.block_instance.district_id] #[slot.unit_number]")
	apply_apartment_environment(slot, record)

	var/turf/landing_turf = get_apartment_landing_turf(slot)
	// No mailbox spawn here, unlike the floating-reservation path above - a district slot's mailbox is permanent
	// block architecture, wired once at registration time. The cap hooks are not: they only do anything inside a
	// loaded, owned unit, so they follow ownership rather than the block.
	register_slot_cap_signals(slot)

	slot.is_loaded = TRUE
	slot.is_loading = FALSE
	active_owned_apartments[owner_key(slot.owner_ckey, slot.owner_slot_index)] = slot
	return landing_turf

/// Reverts a loaded district slot back to vacant - the district counterpart to release_apartment_reservation().
/// Assumes the slot has already been saved. Ownership is untouched here, only loadedness.
/datum/controller/subsystem/apartments/proc/unload_slot_apartment(datum/district_slot/slot)
	if(!slot.is_loaded)
		return
	log_game("District unit ([slot.block_instance.district_id] Unit [slot.unit_number]) unloading to vacant shell - was showing '[slot.loaded_template?.name]'.")

	// Before anything touches the footprint - the vacant shell that replaces this one gets its own footprint, and
	// leaving the hooks behind would keep enforcing a cap on a unit nobody owns.
	unregister_slot_cap_signals(slot)

	// Evacuate before clearing objects, not after - force-moving a living mob (possibly the owner, since selling
	// isn't gated on occupancy) fires their own Exited() -> burn_the_sheets() -> save chain reentrantly; clearing
	// first would let that reentrant save capture an already-emptied room.
	var/list/current_bounds = resolve_apartment_bounds(slot)
	if(current_bounds)
		evacuate_reservation_occupants(current_bounds[APARTMENT_BOUNDS_TURFS])

	clear_template_placed_objects(slot)
	// The mailbox is untouched here - permanent block architecture; its ownership fields are cleared separately
	// by release_slot().

	var/datum/district_definition/definition = SSdistricts.district_definitions[slot.block_instance.district_id]
	var/datum/map_template/condo/vacant_template = definition?.resolve_vacant_template_for_room_type(slot.room_type)
	if(vacant_template)
		var/turf/bottom_left_turf = solve_interior_bottom_left(slot, vacant_template)
		var/list/vacant_bounds
		if(bottom_left_turf)
			// Evacuate strictly before the load - turf.empty() inside it force-qdel()s anything still standing here.
			var/list/vacant_footprint = predicted_footprint_at(bottom_left_turf, vacant_template)
			evacuate_reservation_occupants(vacant_footprint)
			condo_clear_turf_self_registrations(vacant_footprint)
			vacant_bounds = load_condo_template(vacant_template, bottom_left_turf, centered = FALSE)
		if(vacant_bounds)
			slot.bottom_left = locate(vacant_bounds[MAP_MINX], vacant_bounds[MAP_MINY], vacant_bounds[MAP_MINZ])
			consume_entrance_marker(vacant_bounds)
			rotate_loaded_interior(slot, vacant_bounds, vacant_template)
			slot.loaded_template = vacant_template
		else
			// Only adopt the vacant template if it actually loaded - otherwise bottom_left still points at the old
			// interior's origin, and pairing it with the new template's dimensions yields a bogus footprint.
			slot.loaded_template = null
	else
		slot.loaded_template = null
	refresh_slot_footprint_turfs(slot)
	condo_rederive_baseturfs(slot.footprint_turfs)

	active_owned_apartments -= owner_key(slot.owner_ckey, slot.owner_slot_index)
	slot.is_loaded = FALSE

/// Saves (if loaded and owned) and clears a district slot's own physical/loadedness state, for a whole-district
/// unload - never called for the routine "owner just walked out" case. Deliberately does not load the vacant
/// shell - the caller is about to force-clear every turf's contents across the whole block regardless.
/datum/controller/subsystem/apartments/proc/save_and_clear_slot_for_district_unload(datum/district_slot/slot)
	if(slot.is_loaded && slot.owner_ckey)
		snapshot_and_save_apartment(slot.owner_ckey, slot.owner_slot_index, slot)
	// This path bypasses unload_slot_apartment() entirely, so the cap hooks have to come off here or they outlive the
	// unit - turfs keep their signal registrations across ChangeTurf, so they'd still be armed under whatever the next
	// load puts there.
	unregister_slot_cap_signals(slot)
	// Not qdel()'d - the mailbox is part of the block's own turfs, about to be wiped wholesale by the caller.
	slot.mailbox = null
	active_owned_apartments -= owner_key(slot.owner_ckey, slot.owner_slot_index)
	slot.is_loaded = FALSE
	slot.loaded_template = null
	slot.bottom_left = null
	slot.footprint_turfs = null

/// The turf footprint `template` will occupy if loaded at `bottom_left` right now (centered = FALSE), computed
/// ahead of calling load() so evacuate_reservation_occupants() can identify the danger zone first.
/datum/controller/subsystem/apartments/proc/predicted_footprint_at(turf/bottom_left, datum/map_template/template)
	if(!bottom_left)
		return list()
	var/turf/top_right = locate(
		min(world.maxx, bottom_left.x + template.width - 1),
		min(world.maxy, bottom_left.y + template.height - 1),
		bottom_left.z,
	)
	if(!top_right)
		return list()
	return block(bottom_left, top_right)

/// Shared by get_apartment_landing_turf()/get_apartment_mailbox_turf() - takes a template's own authored local
/// offset, rotates/mirrors it to match this container's actual entrance_dir, then locate()s it off bottom_left.
/datum/controller/subsystem/apartments/proc/resolve_apartment_offset_turf(container, list/bounds, x_offset, y_offset)
	var/turf/bottom_left = bounds[APARTMENT_BOUNDS_BOTTOM_LEFT]
	var/datum/map_template/condo/loaded_template = bounds[APARTMENT_BOUNDS_TEMPLATE]
	var/rotation = get_slot_rotation(container, loaded_template)
	var/mirrored = get_slot_mirrored(container)
	if(rotation || mirrored)
		var/list/rotated_offset = rotate_local_offset(x_offset, y_offset, loaded_template.width, loaded_template.height, rotation, mirrored)
		x_offset = rotated_offset[1]
		y_offset = rotated_offset[2]
	return locate(
		bottom_left.x + x_offset,
		bottom_left.y + y_offset,
		bottom_left.z,
	)

/datum/controller/subsystem/apartments/proc/get_apartment_landing_turf(container)
	var/list/bounds = resolve_apartment_bounds(container)
	if(!bounds || !bounds[APARTMENT_BOUNDS_TEMPLATE])
		return null
	var/datum/map_template/condo/loaded_template = bounds[APARTMENT_BOUNDS_TEMPLATE]
	return resolve_apartment_offset_turf(container, bounds, loaded_template.landing_zone_x_offset, loaded_template.landing_zone_y_offset)

/// Where this apartment's lost & found mailbox spawns - reads a template's mailbox_x/y_offset, falling back to
/// the landing zone offsets when unset.
/datum/controller/subsystem/apartments/proc/get_apartment_mailbox_turf(container)
	var/list/bounds = resolve_apartment_bounds(container)
	if(!bounds || !bounds[APARTMENT_BOUNDS_TEMPLATE])
		return null
	var/datum/map_template/condo/loaded_template = bounds[APARTMENT_BOUNDS_TEMPLATE]
	var/x_offset = !isnull(loaded_template.mailbox_x_offset) ? loaded_template.mailbox_x_offset : loaded_template.landing_zone_x_offset
	var/y_offset = !isnull(loaded_template.mailbox_y_offset) ? loaded_template.mailbox_y_offset : loaded_template.landing_zone_y_offset
	return resolve_apartment_offset_turf(container, bounds, x_offset, y_offset)

/// Stamps ownership metadata onto the /area/misc/condo instance the template just loaded into - what distinguishes
/// an owned apartment from an ordinary shared-room-number condo.
/datum/controller/subsystem/apartments/proc/link_owned_apartment_turfs(container, list/record)
	var/turf/bottom_left = get_apartment_bottom_left(container)
	if(!bottom_left)
		return
	var/area/misc/condo/current_area = get_area(bottom_left)
	if(!istype(current_area)) // a template whose .dmm declares the wrong area - a mapping mistake, not a crash
		log_game("Apartment ([record["owner_ckey"]]::[record["owner_slot_index"]]) loaded into [current_area?.type || "null"] instead of /area/misc/condo - ownership not linked; fix the template's area.")
		return
	current_area.name = "[record["owner_display_name"] || "Someone"]'s Apartment"
	current_area.owner_ckey = record["owner_ckey"]
	current_area.owner_slot_index = record["owner_slot_index"]
	if(istype(container, /datum/district_slot))
		current_area.owning_slot = container
	else
		current_area.reservation = container

/// Unconditionally deletes every object the template load just created, across every reservation turf - no flag,
/// no baseline snapshot. Only ever touches objects, never turfs.
/datum/controller/subsystem/apartments/proc/clear_template_placed_objects(container)
	var/list/bounds = resolve_apartment_bounds(container)
	if(!bounds)
		return
	var/cleared = 0
	for(var/turf/current_turf as anything in bounds[APARTMENT_BOUNDS_TURFS])
		// Iterate a snapshot - qdel()ing the current element while iterating its own list can skip the next one.
		for(var/obj/placed as anything in current_turf.contents.Copy())
			if(!condo_safe_to_persist(placed))
				continue
			qdel(placed)
			cleared++
	log_game("Apartment reservation at [bounds[APARTMENT_BOUNDS_BOTTOM_LEFT]]: cleared [cleared] template-placed object(s) before restore.")

/// Recreates every saved object at its saved offset. Re-validates saved vars against the type's current
/// condo_get_save_vars() as defense in depth against a stale or tampered save file.
/datum/controller/subsystem/apartments/proc/restore_apartment_objects(container, list/record)
	var/list/bounds = resolve_apartment_bounds(container)
	if(!bounds)
		return
	var/turf/bottom_left = bounds[APARTMENT_BOUNDS_BOTTOM_LEFT]

	var/skipped = 0
	var/restored = 0
	for(var/list/entry as anything in record["objects"])
		var/obj/entry_type = text2path(entry["type"])
		// Same blacklist re-check the container-contents restore already does - the save side excludes these too,
		// so this only ever matters for a stale or hand-edited file.
		if(!entry_type || !ispath(entry_type, /obj) || is_path_in_list(entry_type, SScondos.item_blacklist))
			skipped++
			continue

		var/turf/spawn_turf = locate(bottom_left.x + entry["offset_x"], bottom_left.y + entry["offset_y"], bottom_left.z)
		if(!spawn_turf)
			skipped++
			continue

		// Unconditional instantiate - clear_template_placed_objects() already guaranteed a clean slate.
		var/obj/placed = new entry_type(spawn_turf)
		restored++

		if(entry["dir"])
			placed.setDir(entry["dir"])
		apply_condo_atom_vars(placed, entry["vars"])
		// Same thing SSminor_mapping does after spawning satchels: COMSIG_OBJ_HIDE only fires from levelupdate(), so
		// anything placed onto an already-restored floor has to be told its tile state or it renders on top of it.
		SEND_SIGNAL(placed, COMSIG_OBJ_HIDE, spawn_turf.underfloor_accessibility)
		if(entry["contents"])
			restore_condo_container_contents(placed, entry["contents"])

	log_game("Apartment ([record["owner_ckey"]]::[record["owner_slot_index"]]) restore: [restored] object(s) instantiated from [length(record["objects"])] saved entr[length(record["objects"]) == 1 ? "y" : "ies"][skipped ? ", [skipped] skipped (no longer valid)" : ""].")

/// Recreates a saved container's contents (recursively, up to CONDO_CONTAINER_MAX_NESTING_DEPTH) inside the
/// already-restored container. Qdels whatever's already inside first so nothing doubles up.
/datum/controller/subsystem/apartments/proc/restore_condo_container_contents(obj/container, list/contents_entries, depth = 0)
	for(var/obj/existing as anything in container.contents.Copy())
		qdel(existing)
	if(depth >= CONDO_CONTAINER_MAX_NESTING_DEPTH)
		return
	for(var/list/contained_entry as anything in contents_entries)
		var/obj/contained_type = text2path(contained_entry["type"])
		if(!contained_type || !ispath(contained_type, /obj) || is_path_in_list(contained_type, SScondos.item_blacklist))
			continue
		var/obj/contained = new contained_type(container)
		// /datum/storage tracks its contents by listening for COMSIG_ATOM_ENTERED on its parent, which new(loc)
		// never fires - unlike restored turf placements, which need no Entered() at all.
		container.Entered(contained, null)
		apply_condo_atom_vars(contained, contained_entry["vars"])
		if(contained_entry["contents"])
			restore_condo_container_contents(contained, contained_entry["contents"], depth + 1)

/// Rebuilds every saved constructed wall/floor at its saved offset, on top of whatever the template just loaded
/// there. Runs before restore_apartment_objects() so furniture lands on the final floor, not a mid-transition one.
/datum/controller/subsystem/apartments/proc/restore_apartment_turfs(container, list/record)
	var/list/bounds = resolve_apartment_bounds(container)
	if(!bounds)
		return
	var/turf/bottom_left = bounds[APARTMENT_BOUNDS_BOTTOM_LEFT]

	// Resolved fully before any ChangeTurf(), so the atmos prepass severs exactly the turfs being replaced -
	// usually a handful of player-built walls, not the whole footprint.
	var/skipped = 0
	var/list/pending_turf_changes = list() // target turf -> list(resolved type, saved entry)
	for(var/list/entry as anything in record["turfs"])
		var/turf/entry_type = text2path(entry["type"])
		if(!entry_type || !ispath(entry_type, /turf) || !entry_type::condo_constructible)
			skipped++
			continue
		var/turf/target_turf = locate(bottom_left.x + entry["offset_x"], bottom_left.y + entry["offset_y"], bottom_left.z)
		if(!target_turf)
			skipped++
			continue
		pending_turf_changes[target_turf] = list(entry_type, entry)

	var/list/turfs_to_replace = list()
	for(var/turf/target_turf as anything in pending_turf_changes)
		if(target_turf.type != pending_turf_changes[target_turf][1])
			turfs_to_replace += target_turf
	condo_atmos_prepass(turfs_to_replace)
	condo_clear_turf_self_registrations(turfs_to_replace)

	for(var/turf/target_turf as anything in pending_turf_changes)
		var/turf/entry_type = pending_turf_changes[target_turf][1]
		var/list/entry = pending_turf_changes[target_turf][2]
		var/turf/final_turf = target_turf
		if(target_turf.type != entry_type)
			// Same construction flag every wall/floor build already uses - keeps a rebuilt tile from randomly
			// depressurizing. ChangeTurf() replaces the turf instance, hence final_turf.
			final_turf = target_turf.ChangeTurf(entry_type, flags = CHANGETURF_INHERIT_AIR | CHANGETURF_INHERIT_MOUNTS)
		if(entry["dir"])
			final_turf.setDir(entry["dir"])
		apply_condo_atom_vars(final_turf, entry["vars"])

	if(skipped)
		log_game("Apartment ([record["owner_ckey"]]::[record["owner_slot_index"]]) restore skipped [skipped] saved turf(s) that no longer resolve to a valid condo_constructible type.")

/// Applies saved cosmetic vars to a freshly-restored atom, validating both that the var is still save-relevant for
/// its current type and that the value itself is sane - never trusts the JSON blob as executable intent.
/datum/controller/subsystem/apartments/proc/apply_condo_atom_vars(atom/target, list/saved_vars)
	if(!target || QDELETED(target) || !saved_vars)
		return
	// /turf/open/get_save_vars() rewrites initial_gas_mix to whatever air is present as a side effect of being
	// called (map_export.dm). That's the map exporter's intent, but here the call only builds a validation
	// allowlist, so the write is preserved around it rather than left to bake ambient air into a restored turf.
	var/is_open_turf = isopenturf(target)
	var/preserved_initial_gas_mix = is_open_turf ? target.vars["initial_gas_mix"] : null
	var/list/current_save_vars = condo_get_save_vars(target)
	if(is_open_turf)
		target.vars["initial_gas_mix"] = preserved_initial_gas_mix
	for(var/var_name in saved_vars)
		if(!(var_name in current_save_vars))
			continue
		var/value = saved_vars[var_name]
		if(islist(value))
			continue
		switch(var_name)
			if("color")
				if(!istext(value))
					continue
				target.color = value
			if("name")
				if(!istext(value))
					continue
				target.name = copytext(value, 1, MAX_NAME_LEN)
			if("pixel_x")
				if(!isnum(value))
					continue
				// A generous multiple of one tile, not a single tile - large-sprite wall fixtures can legitimately
				// carry an offset like -64 as their correctly-mounted position.
				target.pixel_x = clamp(value, -4 * ICON_SIZE_X, 4 * ICON_SIZE_X)
			if("pixel_y")
				if(!isnum(value))
					continue
				target.pixel_y = clamp(value, -4 * ICON_SIZE_Y, 4 * ICON_SIZE_Y)
			if("amount")
				if(!isnum(value) || value <= 0)
					continue
				target.vars[var_name] = isstack(target) ? min(value, target.vars["max_amount"]) : value
			else
				target.vars[var_name] = value

/// Reserves/loads the apartment if needed and moves user into it. Used by the PDA's "go home" action and the
/// relocation queue drain. Remembers where the user was standing first, so the door can send them back later.
/datum/controller/subsystem/apartments/proc/enter_owned_apartment(ckey, slot_index, mob/user)
	var/turf/origin = get_turf(user)
	var/turf/landing_turf = prepare_apartment_reservation(ckey, slot_index)
	if(!landing_turf)
		return FALSE
	if(!user.forceMove(landing_turf))
		return FALSE
	// "Go home" while already standing in a condo would overwrite the remembered station location with an
	// in-apartment turf, leaving the exit door nowhere real to send them back to.
	if(!istype(get_area(origin), /area/misc/condo))
		remember_return_location(user, origin)
	do_sparks(3, FALSE, landing_turf)
	return TRUE

/// Prompts a living occupant to leave their apartment and sends them back to wherever they were before entering
/// (falling back to find_safe_turf()) - called from the door's exit interaction.
/datum/controller/subsystem/apartments/proc/prompt_apartment_exit(turf/door_turf, mob/living/user)
	if(!isliving(user) || !user.mind)
		return
	if(tgui_alert(user, "Are you ready to leave your apartment?", "Exit", list("Leave", "Stay")) != "Leave")
		return
	if(HAS_TRAIT(user, TRAIT_IMMOBILIZED) || (get_dist(door_turf, get_turf(user)) > 1)) //no teleporting around if they're dead or moved away during the prompt.
		return

	var/turf/destination = get_return_location(user) || find_safe_turf()
	if(!destination)
		to_chat(user, span_warning("Nowhere to send you back to - try again in a moment."))
		return
	if(!user.forceMove(destination))
		return
	clear_return_location(user)
	do_sparks(3, FALSE, get_turf(user))

/// Throttled AFK safety net, orchestrating the two independent sweeps below - a district apartment no longer
/// unloads on ordinary exit, so "save and eject a sole occupant" and "keep AFK bodies from blocking a district
/// from ever emptying" aren't the same operation anymore.
/datum/controller/subsystem/apartments/proc/run_idle_sweep()
	run_legacy_idle_sweep()
	run_district_afk_sweep()

/// Saves and ejects any legacy floating-reservation apartment whose sole occupant has been idle past the
/// configured threshold, so a disconnected client can't pin a reservation open forever.
/datum/controller/subsystem/apartments/proc/run_legacy_idle_sweep()
	var/idle_threshold = CONFIG_GET(number/apartment_idle_kick_minutes) MINUTES
	for(var/key in active_owned_apartments.Copy())
		var/container = active_owned_apartments[key]
		if(istype(container, /datum/district_slot))
			continue
		var/turf/bottom_left = get_apartment_bottom_left(container)
		if(!bottom_left)
			continue
		var/area/misc/condo/current_area = get_area(bottom_left)
		var/list/living_mobs = current_area.get_all_contents_type(/mob/living)

		var/mob/living/sole_occupant
		var/multiple_occupants = FALSE
		for(var/mob/living/living_mob as anything in living_mobs)
			if(!living_mob.mind)
				continue
			if(sole_occupant)
				multiple_occupants = TRUE
				break
			sole_occupant = living_mob

		if(multiple_occupants || !sole_occupant)
			continue
		if(!is_idle_past_threshold(sole_occupant, idle_threshold))
			continue

		// Saved and released before the move, unlike the district sweep - this reservation exists only while occupied.
		reset_owned_apartment(current_area, sole_occupant, force_unload = TRUE)
		evict_idle_occupant(sole_occupant, "You've been idle too long - your apartment has been saved and you've been moved along.")

/// Whether this mob has been idle past the configured threshold. A null client (fully disconnected) is
/// immediately eligible - nobody could still be "using" the space.
/datum/controller/subsystem/apartments/proc/is_idle_past_threshold(mob/living/occupant, idle_threshold)
	return !occupant.client || occupant.client.is_afk(idle_threshold)

/// Sends an idled-out occupant back where they came from (falling back to find_safe_turf()) and tells them why.
/// Shared by both idle sweeps, which differ in what they scan and what they save - not in how they evict.
/datum/controller/subsystem/apartments/proc/evict_idle_occupant(mob/living/occupant, message)
	to_chat(occupant, span_warning(message))
	var/turf/fallback = get_return_location(occupant) || find_safe_turf()
	if(fallback && occupant.forceMove(fallback))
		clear_return_location(occupant)

/// Kicks disconnected/AFK bodies out of any currently-loaded district - not a per-slot save+unload, since a
/// motionless body sitting anywhere in a district (hallway or apartment) would otherwise count as "presence"
/// forever, blocking the empty-district timer from starting. forceMove() alone is enough - if they were inside a
/// loaded apartment, that move naturally triggers a normal, non-unloading save via Exited().
/datum/controller/subsystem/apartments/proc/run_district_afk_sweep()
	var/list/loaded_district_zs = list()
	for(var/district_id in SSdistricts.districts)
		var/datum/district/district = SSdistricts.districts[district_id]
		if(district.is_loaded && district.z_value)
			loaded_district_zs["[district.z_value]"] = TRUE
	if(!length(loaded_district_zs))
		return

	// One pass over the mob list rather than one per district - the z lookup above already says which are in scope.
	var/idle_threshold = CONFIG_GET(number/apartment_idle_kick_minutes) MINUTES
	for(var/mob/living/living_mob as anything in GLOB.mob_living_list)
		if(!living_mob.mind || !loaded_district_zs["[living_mob.z]"])
			continue
		if(!is_idle_past_threshold(living_mob, idle_threshold))
			continue
		evict_idle_occupant(living_mob, "You've been idle too long - you've been moved along.")
