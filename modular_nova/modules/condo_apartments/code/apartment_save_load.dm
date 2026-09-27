/// Every condo template load in this module goes through here instead of calling template.load() directly - resets
/// template.cached_map's own loaded_areas so a second placement of the same cached template can't reuse (or reuse
/// an already-qdel'd) area instance from wherever it was placed last. A no-op for a template without keep_cached_map.
/// skip_same_type leaves a turf untouched when the template already matches it - only safe where the caller has
/// already cleared the footprint's contents, since it also preserves that turf's runtime state.
/// Pass created_atoms to have a returns_created_atoms template hand back everything this load instantiated - saves
/// the caller re-walking the whole footprint's contents to find what the map loader already enumerated.
/// Set apply_apartment_turf_change_options FALSE for legacy condo loads which need serialization but must preserve the
/// template's own one-shot turf options exactly instead of applying the apartment shell rewrite policy.
/proc/load_condo_template(
	datum/map_template/template,
	turf/T,
	centered = FALSE,
	skip_same_type = FALSE,
	list/created_atoms,
	trusted_apartment_turf_change = FALSE,
	apply_apartment_turf_change_options = TRUE,
)
	var/static/list/templates_loading = list()
	if(!template || QDELETED(template) || !T || QDELETED(T))
		return
	// A cached parsed map and its owning template both carry per-load mutable state. The map reader and atom
	// initialization can yield, so serialize only callers sharing this exact template datum; unrelated templates may
	// still load concurrently. The second validity check closes the wait window before any caller-owned state mutates.
	UNTIL(!templates_loading[template])
	if(QDELETED(template) || QDELETED(T))
		return
	templates_loading[template] = TRUE

	var/old_extra_changeturf_flags = template.extra_changeturf_flags
	var/old_skip_same_type_turfs = template.skip_same_type_turfs
	var/old_returns_created_atoms = template.returns_created_atoms
	var/list/old_created_atoms = template.created_atoms
	var/datum/parsed_map/original_cached_map = template.cached_map
	var/list/old_loaded_areas = original_cached_map?.loaded_areas
	if(original_cached_map)
		original_cached_map.loaded_areas = list()
	if(apply_apartment_turf_change_options)
		// Every apartment-system load rewrites turfs that may already carry wallmounted fixtures in place.
		template.extra_changeturf_flags = CHANGETURF_INHERIT_MOUNTS | (trusted_apartment_turf_change ? CHANGETURF_IGNORE_APARTMENT_SHELL : NONE)
		template.skip_same_type_turfs = skip_same_type
	// SSatoms appends into this list rather than replacing it, and a keep_cached_map template outlives its loads, so
	// it has to start empty or every load inherits the last one's atoms.
	if(!isnull(created_atoms))
		template.returns_created_atoms = TRUE
	if(template.returns_created_atoms)
		template.created_atoms = list()
	. = template.load(T, centered = centered)
	if(!isnull(created_atoms) && islist(template.created_atoms))
		created_atoms += template.created_atoms

	// Restore every wrapper-owned field and list identity before another waiter can acquire this template. In
	// particular, do not leave the most recent placement's area instances or created-atom output on a cached template.
	if(!QDELETED(template))
		template.extra_changeturf_flags = old_extra_changeturf_flags
		template.skip_same_type_turfs = old_skip_same_type_turfs
		template.returns_created_atoms = old_returns_created_atoms
		template.created_atoms = old_created_atoms
	if(original_cached_map && !QDELETED(original_cached_map))
		original_cached_map.loaded_areas = old_loaded_areas
	templates_loading -= template

/// Installs one complete coordinate table only after every template turf has classified successfully.
/datum/controller/subsystem/apartments/proc/capture_apartment_layout(container)
	var/list/turfs = get_apartment_turfs(container)
	if(!length(turfs))
		return FALSE
	var/datum/apartment_layout_policy/old_layout = get_apartment_layout(container)
	var/datum/apartment_layout_policy/layout = new(container, ++next_layout_generation)
	if(!layout.capture(turfs))
		qdel(layout)
		// The candidate temporarily owns the subsystem's fast lookup while both policies remain signal-bound.
		// Restore the authenticated old generation when candidate capture fails.
		for(var/turf/governed as anything in old_layout?.governed_turfs)
			layout_policy_by_turf[governed] = old_layout
		return FALSE
	if(istype(container, /datum/district_slot))
		var/datum/district_slot/slot = container
		slot.apartment_layout = layout
	else
		var/datum/turf_reservation/condo/reservation = container
		reservation.apartment_layout = layout
	if(old_layout && old_layout != layout)
		layout.inherit_resistance_ownership(old_layout)
		qdel(old_layout)
	return TRUE

/datum/controller/subsystem/apartments/proc/get_apartment_layout(container)
	if(istype(container, /datum/district_slot))
		var/datum/district_slot/slot = container
		return slot.apartment_layout
	var/datum/turf_reservation/condo/reservation = container
	return reservation?.apartment_layout

/datum/controller/subsystem/apartments/proc/detach_apartment_layout(container)
	if(istype(container, /datum/district_slot))
		var/datum/district_slot/slot = container
		QDEL_NULL(slot.apartment_layout)
		return
	var/datum/turf_reservation/condo/reservation = container
	if(istype(reservation))
		QDEL_NULL(reservation.apartment_layout)

/// Whether `thing` is a district block's own permanent architecture (a unit door or mailbox) - it shares tiles
/// with interior footprints by design but is never interior content: never saved, never rotated, never cleared.
/proc/is_district_block_architecture(obj/thing)
	return istype(thing, /obj/machinery/door/airlock/district_slot) 		|| istype(thing, /obj/structure/apartment_mailbox) 		|| istype(thing, /obj/structure/fans/tiny/invisible)

/// Whether `thing` is safe to persist inside an apartment save - excludes command-unique items, contraband,
/// holograms, and block-owned permanent architecture.
/proc/condo_safe_to_persist(obj/thing)
	var/datum/apartment_persistence_result/result = SSapartments?.persistence_policy?.classify_live_atom(thing)
	return result?.classification == APARTMENT_PERSIST_ALLOWED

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
	var/turf/bottom_left = length(reservation?.bottom_left_turfs) ? reservation.bottom_left_turfs[1] : null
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
	return length(reservation?.bottom_left_turfs) ? reservation.reserved_turfs : null

/// This container's bottom-left origin turf, without building a full bounds list. Null if it isn't loaded.
/datum/controller/subsystem/apartments/proc/get_apartment_bottom_left(container)
	if(istype(container, /datum/district_slot))
		var/datum/district_slot/slot = container
		return (slot.bottom_left && slot.loaded_template) ? slot.bottom_left : null
	var/datum/turf_reservation/condo/reservation = container
	return length(reservation?.bottom_left_turfs) ? reservation.bottom_left_turfs[1] : null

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

/// One stable, canonical view of the live apartment. `fingerprint` covers only persistable content; mobs, atmos
/// processing, damage, smoothing refreshes, and protected runtime architecture never enter this datum.
/datum/apartment_snapshot
	var/list/objects = list()
	var/list/turfs = list()
	var/list/environment = list()
	var/fingerprint
	var/datum/apartment_prepared_envelope/prepared_envelope
	/// Runtime-only strong references used to prove that a later handoff still owns the exact graph captured here.
	/// `live_roots` is index-aligned with `objects`; `live_atoms` is the complete canonical pre-order traversal.
	/// The keyed maps preserve each atom, its strong original loc, parent identity, and persistent sibling ordinal.
	/// None of these fields enter as_record().
	var/list/live_roots = list()
	var/list/live_atoms = list()
	var/list/live_atoms_by_ref = list()
	var/list/live_original_locs_by_ref = list()
	var/list/live_parent_refs_by_ref = list()
	var/list/live_sibling_ordinals_by_ref = list()
	var/manifest_complete = FALSE
	/// Authenticated content generation whose independently decoded serialized sections replaced this snapshot's.
	var/authenticated_generation
	/// Exact normalized transaction owner key independently supplied by the checkpoint boundary.
	var/authenticated_owner_key
	/// Independent runtime copy of the exact authority publication paired with authenticated_generation.
	var/list/authenticated_authority

/datum/apartment_snapshot/Destroy()
	QDEL_NULL(prepared_envelope)
	objects = null
	turfs = null
	environment = null
	fingerprint = null
	live_roots = null
	live_atoms = null
	live_atoms_by_ref = null
	live_original_locs_by_ref = null
	live_parent_refs_by_ref = null
	live_sibling_ordinals_by_ref = null
	manifest_complete = FALSE
	authenticated_generation = null
	authenticated_owner_key = null
	authenticated_authority = null
	return ..()

/// Adds one allowed object at the same point it enters the canonical pre-order traversal.
/datum/apartment_snapshot/proc/record_live_atom(atom/target, atom/captured_parent, persistent_sibling_ordinal)
	if(manifest_complete || !target || QDELETED(target) || !captured_parent || QDELETED(captured_parent))
		return FALSE
	if(target.loc != captured_parent || !isnum(persistent_sibling_ordinal) || persistent_sibling_ordinal < 1 || persistent_sibling_ordinal != round(persistent_sibling_ordinal))
		return FALSE
	var/reference_key = REF(target)
	if(!isnull(live_atoms_by_ref[reference_key]))
		return FALSE
	live_atoms += target
	live_atoms_by_ref[reference_key] = target
	live_original_locs_by_ref[reference_key] = target.loc
	live_parent_refs_by_ref[reference_key] = REF(captured_parent)
	live_sibling_ordinals_by_ref[reference_key] = persistent_sibling_ordinal
	return TRUE

/// Seals the runtime identity manifest only after its complete graph is still at the locations and relative order
/// observed by the canonical traversal. This validates identity only; serialized bytes remain owned by as_record().
/datum/apartment_snapshot/proc/finalize_live_manifest(
	list/visited,
	datum/apartment_persistence_budget/budget,
	list/footprint_turfs,
	datum/apartment_persistence_policy/policy,
)
	SHOULD_NOT_SLEEP(TRUE)
	if(manifest_complete || !islist(visited) || !budget || !length(footprint_turfs) || !policy)
		return FALSE
	var/root_count = length(live_roots)
	var/atom_count = length(live_atoms)
	if(root_count != length(objects) || root_count != budget.top_level_count)
		return FALSE
	if(atom_count != length(visited) || atom_count != budget.total_count || atom_count != length(live_atoms_by_ref))
		return FALSE
	if(atom_count != length(live_original_locs_by_ref) || atom_count != length(live_parent_refs_by_ref) || atom_count != length(live_sibling_ordinals_by_ref))
		return FALSE

	var/observed_root_count = 0
	for(var/index = 1; index <= atom_count; index++)
		var/atom/target = live_atoms[index]
		if(!target || QDELETED(target))
			return FALSE
		var/reference_key = REF(target)
		if(live_atoms_by_ref[reference_key] != target || visited[reference_key] != target)
			return FALSE
		var/atom/original_loc = live_original_locs_by_ref[reference_key]
		var/parent_reference_key = live_parent_refs_by_ref[reference_key]
		if(!original_loc || QDELETED(original_loc) || target.loc != original_loc || REF(original_loc) != parent_reference_key)
			return FALSE
		if(isturf(original_loc))
			observed_root_count++
			if(live_roots[observed_root_count] != target)
				return FALSE
		else if(live_atoms_by_ref[parent_reference_key] != original_loc)
			return FALSE

		var/current_persistent_ordinal = 0
		var/matched_captured_ordinal = FALSE
		for(var/atom/sibling as anything in original_loc.contents)
			var/sibling_reference_key = REF(sibling)
			if(live_parent_refs_by_ref[sibling_reference_key] != parent_reference_key)
				continue
			current_persistent_ordinal++
			if(sibling == target)
				matched_captured_ordinal = current_persistent_ordinal == live_sibling_ordinals_by_ref[reference_key]
				break
		if(!matched_captured_ordinal)
			return FALSE
	if(observed_root_count != root_count)
		return FALSE

	// A get_save_vars() implementation runs inside the traversal. Seal against any implementation-owned side
	// effect that inserted another persistent root/child after its parent was already enumerated: rescan the whole
	// bounded footprint and require exact membership and persistent-relative order, not merely the captured subset.
	var/list/expected_roots_by_turf = list()
	var/list/expected_children_by_parent = list()
	for(var/atom/target as anything in live_atoms)
		var/reference_key = REF(target)
		var/atom/original_loc = live_original_locs_by_ref[reference_key]
		var/parent_reference_key = live_parent_refs_by_ref[reference_key]
		var/list/expected_siblings
		if(isturf(original_loc))
			expected_siblings = expected_roots_by_turf[parent_reference_key]
			if(!islist(expected_siblings))
				expected_siblings = list()
				expected_roots_by_turf[parent_reference_key] = expected_siblings
		else
			expected_siblings = expected_children_by_parent[parent_reference_key]
			if(!islist(expected_siblings))
				expected_siblings = list()
				expected_children_by_parent[parent_reference_key] = expected_siblings
		expected_siblings += target

	var/verified_root_count = 0
	for(var/turf/current_turf as anything in footprint_turfs)
		if(!current_turf || QDELETED(current_turf))
			return FALSE
		var/list/expected_roots = expected_roots_by_turf[REF(current_turf)]
		var/observed_ordinal = 0
		for(var/obj/candidate as anything in current_turf)
			if((is_multi_tile_object(candidate) && candidate.loc != current_turf) || is_apartment_runtime_architecture(candidate))
				continue
			var/datum/apartment_persistence_result/classification = policy.classify_live_atom(candidate)
			if(classification.classification == APARTMENT_PERSIST_TRANSIENT)
				continue
			if(classification.classification != APARTMENT_PERSIST_ALLOWED)
				return FALSE
			observed_ordinal++
			verified_root_count++
			if(!islist(expected_roots) || expected_roots[observed_ordinal] != candidate \
				|| live_sibling_ordinals_by_ref[REF(candidate)] != observed_ordinal)
				return FALSE
		if(observed_ordinal != length(expected_roots))
			return FALSE
	if(verified_root_count != root_count)
		return FALSE

	var/verified_child_count = 0
	for(var/atom/parent as anything in live_atoms)
		var/list/expected_children = expected_children_by_parent[REF(parent)]
		var/observed_ordinal = 0
		for(var/atom/child as anything in parent.contents)
			var/datum/apartment_persistence_result/classification = policy.classify_live_atom(child)
			if(classification.classification == APARTMENT_PERSIST_TRANSIENT)
				continue
			if(classification.classification != APARTMENT_PERSIST_ALLOWED)
				return FALSE
			observed_ordinal++
			verified_child_count++
			if(!islist(expected_children) || expected_children[observed_ordinal] != child \
				|| live_sibling_ordinals_by_ref[REF(child)] != observed_ordinal)
				return FALSE
		if(observed_ordinal != length(expected_children))
			return FALSE
	if(verified_root_count + verified_child_count != atom_count)
		return FALSE
	manifest_complete = TRUE
	return TRUE

/// Replaces only the serialized sections with a separately decoded, owner-bound authenticated store result.
/// The runtime manifest remains sealed and keeps its original strong identities for the physical handoff.
/datum/apartment_snapshot/proc/retain_authenticated_content_result(
	datum/apartment_content_store_result/result,
	datum/apartment_content_store/store,
	expected_owner_key,
	list/expected_authority,
)
	if(!manifest_complete || !isnull(authenticated_generation) || !isnull(authenticated_owner_key) \
		|| !store || !istext(expected_owner_key) || !length(expected_owner_key) || !islist(expected_authority) || !result?.success \
		|| result.reason != APARTMENT_CONTENT_STORE_SUCCESS || result.recovered_previous)
		return FALSE
	var/list/authority = result.authority
	var/list/owner = store.normalized_owner(expected_authority?["owner_ckey"], expected_authority?["owner_slot_index"])
	var/generation = authority?["current_generation"]
	if(!owner || owner["key"] != expected_owner_key \
		|| !store.is_valid_authority(expected_authority, owner) \
		|| !store.is_valid_authority(authority, owner) \
		|| !deep_compare_list(authority, expected_authority) \
		|| authority["has_saved_contents"] != TRUE \
		|| !store.is_valid_content(result.content, generation, owner["key"]))
		return FALSE
	if(!islist(result.content?["objects"]) || !islist(result.content?["turfs"]) || !islist(result.content?["environment"]) \
		|| length(result.content["objects"]) != length(live_roots))
		return FALSE
	if(!deep_compare_list(result.content["objects"], objects) \
		|| !deep_compare_list(result.content["turfs"], turfs) \
		|| !deep_compare_list(result.content["environment"], environment))
		return FALSE

	// Break every nested alias to the typed result before the transaction can retain this snapshot past result qdel.
	var/list/frozen_authority = safe_json_decode(json_encode(authority, JSON_PRETTY_PRINT))
	var/list/frozen_content = safe_json_decode(json_encode(result.content, JSON_PRETTY_PRINT))
	if(!store.is_valid_authority(frozen_authority, owner) \
		|| !deep_compare_list(frozen_authority, authority) \
		|| !store.is_valid_content(frozen_content, generation, owner["key"]) \
		|| length(frozen_content["objects"]) != length(live_roots) \
		|| !deep_compare_list(frozen_content, result.content))
		return FALSE
	var/list/frozen_record = list(
		"objects" = frozen_content["objects"],
		"turfs" = frozen_content["turfs"],
		APARTMENT_RECORD_ENVIRONMENT = frozen_content["environment"],
	)
	var/frozen_fingerprint = rustg_hash_string(RUSTG_HASH_SHA256, json_encode(frozen_record, JSON_PRETTY_PRINT))
	if(!istext(fingerprint) || frozen_fingerprint != fingerprint)
		return FALSE
	objects = frozen_content["objects"]
	turfs = frozen_content["turfs"]
	environment = frozen_content["environment"]
	authenticated_generation = generation
	authenticated_owner_key = expected_owner_key
	authenticated_authority = frozen_authority
	return TRUE

/// Builds a fresh legacy compatibility record from the exact bound authority and retained authenticated bytes.
/// This is an in-memory rollback artifact; it never rereads or promotes a content generation on disk.
/datum/apartment_snapshot/proc/build_authenticated_rollback_record(
	list/bound_authority,
	datum/apartment_content_store/store,
)
	if(!manifest_complete || !store || !isnum(authenticated_generation) || !istext(authenticated_owner_key) \
		|| !length(authenticated_owner_key) || !islist(authenticated_authority) \
		|| !islist(objects) || !islist(turfs) || !islist(environment) \
		|| length(objects) != length(live_roots))
		return null
	var/current_fingerprint = rustg_hash_string(RUSTG_HASH_SHA256, json_encode(as_record(), JSON_PRETTY_PRINT))
	if(!istext(fingerprint) || current_fingerprint != fingerprint)
		return null
	var/list/owner = store.normalized_owner(bound_authority?["owner_ckey"], bound_authority?["owner_slot_index"])
	if(!owner || owner["key"] != authenticated_owner_key || !store.is_valid_authority(bound_authority, owner) \
		|| bound_authority["has_saved_contents"] != TRUE \
		|| bound_authority["current_generation"] != authenticated_generation \
		|| !deep_compare_list(bound_authority, authenticated_authority))
		return null
	var/list/frozen_authority = safe_json_decode(json_encode(bound_authority, JSON_PRETTY_PRINT))
	if(!store.is_valid_authority(frozen_authority, owner) || !deep_compare_list(frozen_authority, bound_authority))
		return null
	var/list/record = frozen_authority
	record["contents_version"] = authenticated_generation
	record["last_saved_at"] = frozen_authority["last_verified_save_at"]
	record["last_saved_round_id"] = frozen_authority["last_verified_save_round_id"]
	record["content_available"] = TRUE
	record["content_recovered_previous"] = FALSE
	record["objects"] = objects
	record["turfs"] = turfs
	record[APARTMENT_RECORD_ENVIRONMENT] = environment
	var/list/frozen_record = safe_json_decode(json_encode(record, JSON_PRETTY_PRINT))
	if(!islist(frozen_record) || !deep_compare_list(frozen_record, record) \
		|| frozen_record["content_available"] != TRUE \
		|| frozen_record["contents_version"] != authenticated_generation \
		|| !islist(frozen_record["objects"]) || !islist(frozen_record["turfs"]) \
		|| !islist(frozen_record[APARTMENT_RECORD_ENVIRONMENT]))
		return null
	return frozen_record

/datum/apartment_snapshot/proc/as_record()
	return list(
		"objects" = objects,
		"turfs" = turfs,
		APARTMENT_RECORD_ENVIRONMENT = environment,
	)

/// Scans one complete live apartment in canonical row-major order and returns a bounded fingerprinted snapshot.
/// Invalid live state fails the whole snapshot; it is never truncated into a new authenticated generation.
/datum/controller/subsystem/apartments/proc/capture_apartment_snapshot(ckey, slot_index, container, mob/notify_mob, obj/prospective_root, atom/prospective_destination, turf/prospective_finish, finish_type, finish_dir, datum/apartment_persistence_result/decision, obj/retiring_root)
	SHOULD_NOT_SLEEP(TRUE)
	decision ||= new
	decision.classification = APARTMENT_PERSIST_DENIED
	decision.reason = APARTMENT_PERSIST_REASON_MALFORMED
	if(!container)
		return null

	var/list/bounds = resolve_apartment_bounds(container)
	if(!bounds)
		return null
	var/turf/bottom_left = bounds[APARTMENT_BOUNDS_BOTTOM_LEFT]

	var/datum/apartment_snapshot/snapshot = new
	var/datum/apartment_persistence_budget/budget = new
	var/list/visited = list()
	var/is_projection = prospective_root || prospective_finish

	for(var/y_offset in 0 to bounds[APARTMENT_BOUNDS_HEIGHT] - 1)
		for(var/x_offset in 0 to bounds[APARTMENT_BOUNDS_WIDTH] - 1)
			var/turf/current_turf = locate(bottom_left.x + x_offset, bottom_left.y + y_offset, bottom_left.z)
			if(!current_turf)
				continue

			if(current_turf == prospective_finish)
				var/datum/apartment_persistence_result/finish_result = persistence_policy.sanitize_saved_finish_entry(list(
					"type" = "[finish_type]", "dir" = finish_dir, "offset_x" = x_offset, "offset_y" = y_offset,
				))
				if(finish_result.classification != APARTMENT_PERSIST_ALLOWED)
					decision.reason = finish_result.reason
					qdel(snapshot)
					return null
				snapshot.turfs += list(finish_result.canonical_entry)
			else if(SSapartments.persistence_policy.get_finish_adapter(current_turf.type))
				var/datum/apartment_persistence_result/finish_result = persistence_policy.build_live_finish_entry(current_turf, x_offset, y_offset)
				if(finish_result.classification != APARTMENT_PERSIST_ALLOWED)
					decision.reason = finish_result.reason
					report_security_rejection(ckey, slot_index, 0, "snapshot", finish_result.reason, list("type" = current_turf.type, "offset_x" = x_offset, "offset_y" = y_offset))
					qdel(snapshot)
					return null
				snapshot.turfs += list(finish_result.canonical_entry)

			var/persistent_root_ordinal = 0
			// /obj-typed, not /atom/movable - mobs are a sibling branch, structurally never considered here.
			var/list/candidates = current_turf.contents
			if(prospective_root)
				candidates = candidates.Copy()
				candidates -= prospective_root
				if(current_turf == prospective_destination)
					candidates += prospective_root
			for(var/obj/placed in candidates)
				if(placed == retiring_root)
					continue
				// A multi-tile object enumerates in the .contents of every turf its bounds overlap - only capture
				// it once, from its actual .loc turf.
				if(placed != prospective_root && is_multi_tile_object(placed) && placed.loc != current_turf)
					continue
				if(is_apartment_runtime_architecture(placed))
					continue
				var/datum/apartment_persistence_result/classification = persistence_policy.classify_live_atom(placed)
				if(classification.classification == APARTMENT_PERSIST_TRANSIENT)
					continue
				if(classification.classification != APARTMENT_PERSIST_ALLOWED)
					decision.reason = classification.reason
					if(notify_mob)
						to_chat(notify_mob, span_warning("Your apartment could not be saved because [placed] is not safe to persist ([classification.reason])."))
					report_security_rejection(ckey, slot_index, 0, "snapshot", classification.reason, list("type" = placed.type, "offset_x" = x_offset, "offset_y" = y_offset))
					qdel(snapshot)
					return null
				persistent_root_ordinal++
				var/datum/apartment_persistence_result/object_result = persistence_policy.measure_live_subtree(
					placed,
					0,
					TRUE,
					budget,
					visited,
					excluded_root = retiring_root,
					manifest = is_projection ? null : snapshot,
					manifest_parent = current_turf,
					persistent_sibling_ordinal = persistent_root_ordinal,
					prospective_root = prospective_root,
					prospective_destination = prospective_destination,
				)
				if(object_result.classification != APARTMENT_PERSIST_ALLOWED)
					decision.reason = object_result.reason
					if(notify_mob)
						to_chat(notify_mob, span_warning("Your apartment could not be saved because its persistent contents exceed a safety limit ([object_result.reason])."))
					report_security_rejection(ckey, slot_index, 0, "snapshot", object_result.reason, list("type" = placed.type, "offset_x" = x_offset, "offset_y" = y_offset, "root_count" = budget.top_level_count, "total_count" = budget.total_count, "depth" = budget.max_depth_seen))
					qdel(snapshot)
					return null
				object_result.canonical_entry["offset_x"] = x_offset
				object_result.canonical_entry["offset_y"] = y_offset
				snapshot.objects += list(object_result.canonical_entry)
				snapshot.live_roots += placed

	var/area/misc/condo/unit_area = get_area(bottom_left)
	var/list/environment_data = istype(unit_area) ? unit_area.environment?.serialize() : null
	snapshot.environment = environment_data || list()
	var/key = owner_key(ckey, slot_index)
	var/datum/apartment_save_state/state = get_apartment_save_state(container)
	var/datum/json_database/apartment_authority/database = authority_registries[key]
	var/list/basis = state?.authority_snapshot || database?.get() || list()
	snapshot.prepared_envelope = content_store.prepare_canonical_envelope(ckey, slot_index, basis, snapshot.as_record())
	if(!snapshot.prepared_envelope.success)
		decision.reason = snapshot.prepared_envelope.reason
		report_security_rejection(ckey, slot_index, snapshot.prepared_envelope.generation, is_projection ? "placement" : "snapshot", snapshot.prepared_envelope.reason == APARTMENT_CONTENT_STORE_OVERSIZED ? "byte_cap" : "malformed", list("byte_count" = snapshot.prepared_envelope.byte_count))
		if(notify_mob)
			to_chat(notify_mob, span_warning("Your apartment could not be saved because its persistent state is too large."))
		qdel(snapshot)
		return null
	snapshot.fingerprint = snapshot.prepared_envelope.content_fingerprint
	if(prospective_root && !visited[REF(prospective_root)])
		qdel(snapshot)
		return null
	if(!is_projection && !snapshot.finalize_live_manifest(visited, budget, bounds[APARTMENT_BOUNDS_TURFS], persistence_policy))
		report_security_rejection(ckey, slot_index, snapshot.prepared_envelope.generation, "snapshot", "malformed", list("root_count" = budget.top_level_count, "total_count" = budget.total_count))
		qdel(snapshot)
		return null
	decision.classification = APARTMENT_PERSIST_ALLOWED
	decision.reason = APARTMENT_PERSIST_REASON_ALLOWED
	return snapshot

/// Commits one snapshot through the owner-bound authenticated store.
/datum/controller/subsystem/apartments/proc/commit_apartment_snapshot(ckey, slot_index, datum/apartment_snapshot/snapshot)
	if(!snapshot)
		return new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_MALFORMED)
	var/datum/apartment_content_store_result/result = commit_apartment_content_result(ckey, slot_index, snapshot.as_record(), snapshot.prepared_envelope)
	if(result.success)
		log_game("Apartment ([ckey]::[slot_index]) saved: [length(snapshot.objects)] object(s), [length(snapshot.turfs)] turf(s).")
	return result

/// Requires the footprint's direct persistent roots to be exactly this ordered subset of the retained roots.
/datum/controller/subsystem/apartments/proc/verify_retained_snapshot_footprint_roots(list/bounds, list/expected_roots)
	if(!islist(bounds) || !islist(expected_roots))
		return FALSE
	var/turf/bottom_left = bounds[APARTMENT_BOUNDS_BOTTOM_LEFT]
	var/observed_root_index = 0
	for(var/y_offset in 0 to bounds[APARTMENT_BOUNDS_HEIGHT] - 1)
		for(var/x_offset in 0 to bounds[APARTMENT_BOUNDS_WIDTH] - 1)
			var/turf/current_turf = locate(bottom_left.x + x_offset, bottom_left.y + y_offset, bottom_left.z)
			if(!current_turf)
				return FALSE
			for(var/obj/placed as anything in current_turf)
				if(is_multi_tile_object(placed) && placed.loc != current_turf)
					continue
				if(is_apartment_runtime_architecture(placed))
					continue
				var/datum/apartment_persistence_result/classification = persistence_policy.classify_live_atom(placed)
				if(classification.classification == APARTMENT_PERSIST_TRANSIENT)
					continue
				if(classification.classification != APARTMENT_PERSIST_ALLOWED)
					return FALSE
				observed_root_index++
				if(expected_roots[observed_root_index] != placed)
					return FALSE
	return observed_root_index == length(expected_roots)

/// Rebuilds only the serialized finish/environment view while the caller still owns an unmutated footprint.
/datum/controller/subsystem/apartments/proc/verify_retained_snapshot_finishes_and_environment(
	list/bounds,
	datum/apartment_snapshot/retained_snapshot,
)
	if(!islist(bounds) || !retained_snapshot || QDELETED(retained_snapshot))
		return FALSE
	var/turf/bottom_left = bounds[APARTMENT_BOUNDS_BOTTOM_LEFT]
	var/list/current_finishes = list()
	for(var/y_offset in 0 to bounds[APARTMENT_BOUNDS_HEIGHT] - 1)
		for(var/x_offset in 0 to bounds[APARTMENT_BOUNDS_WIDTH] - 1)
			var/turf/current_turf = locate(bottom_left.x + x_offset, bottom_left.y + y_offset, bottom_left.z)
			if(!current_turf)
				return FALSE
			if(!persistence_policy.get_finish_adapter(current_turf.type))
				continue
			var/datum/apartment_persistence_result/finish_result = persistence_policy.build_live_finish_entry(current_turf, x_offset, y_offset)
			if(finish_result.classification != APARTMENT_PERSIST_ALLOWED)
				return FALSE
			current_finishes += list(finish_result.canonical_entry)
	if(!deep_compare_list(current_finishes, retained_snapshot.turfs))
		return FALSE
	var/area/misc/condo/unit_area = get_area(bottom_left)
	var/environment_data = istype(unit_area) ? unit_area.environment?.serialize() : null
	if(!isnull(environment_data) && !islist(environment_data))
		return FALSE
	var/list/current_environment = environment_data || list()
	return deep_compare_list(current_environment, retained_snapshot.environment)

/// Recanonicalizes a still-reachable retained graph without mutating the retained snapshot. Seized roots live in
/// per-root isolation cells and may legitimately expose different save vars off-turf, so their exact structural
/// verification belongs to /datum/apartment_content_escrow; this helper intentionally accepts no seized roots.
/datum/controller/subsystem/apartments/proc/verify_retained_snapshot_for_escrow(
	datum/container,
	datum/apartment_snapshot/retained_snapshot,
	obj/effect/abstract/apartment_content_escrow_holder/holder,
	list/seized_roots_by_ref,
	require_no_living_mobs_under_seized_roots = FALSE,
	physical_footprint_unmutated = TRUE,
	require_authenticated = TRUE,
)
	SHOULD_NOT_SLEEP(TRUE)
	if(!container || QDELETED(container) || !retained_snapshot || QDELETED(retained_snapshot) \
		|| !retained_snapshot.manifest_complete \
		|| !islist(retained_snapshot.objects) || !islist(retained_snapshot.turfs) || !islist(retained_snapshot.environment) \
		|| !islist(retained_snapshot.live_roots) || !islist(retained_snapshot.live_atoms))
		return FALSE
	var/current_retained_fingerprint = rustg_hash_string(RUSTG_HASH_SHA256, json_encode(retained_snapshot.as_record(), JSON_PRETTY_PRINT))
	if(!istext(retained_snapshot.fingerprint) || current_retained_fingerprint != retained_snapshot.fingerprint)
		return FALSE
	if(require_authenticated)
		if(!isnum(retained_snapshot.authenticated_generation) || !istext(retained_snapshot.authenticated_owner_key) \
			|| !length(retained_snapshot.authenticated_owner_key) || !islist(retained_snapshot.authenticated_authority) \
			|| retained_snapshot.authenticated_authority["current_generation"] != retained_snapshot.authenticated_generation)
			return FALSE
		var/list/authenticated_owner = content_store.normalized_owner(
			retained_snapshot.authenticated_authority["owner_ckey"],
			retained_snapshot.authenticated_authority["owner_slot_index"],
		)
		if(!authenticated_owner || authenticated_owner["key"] != retained_snapshot.authenticated_owner_key \
			|| !content_store.is_valid_authority(retained_snapshot.authenticated_authority, authenticated_owner))
			return FALSE
	else if(!isnull(retained_snapshot.authenticated_generation) || !isnull(retained_snapshot.authenticated_owner_key) \
		|| !isnull(retained_snapshot.authenticated_authority))
		// An administrator no-checkpoint snapshot is wholly unauthenticated, never a half-bound hybrid.
		return FALSE
	if(isnull(seized_roots_by_ref))
		seized_roots_by_ref = list()
	else if(!islist(seized_roots_by_ref))
		return FALSE
	if(length(seized_roots_by_ref))
		return FALSE
	if(holder && (QDELETED(holder) || !isnull(holder.loc)))
		return FALSE
	if(length(seized_roots_by_ref) && !holder)
		return FALSE

	var/list/bounds = resolve_apartment_bounds(container)
	var/list/current_footprint = bounds?[APARTMENT_BOUNDS_TURFS]
	if(!bounds || !length(current_footprint) \
		|| length(current_footprint) != bounds[APARTMENT_BOUNDS_WIDTH] * bounds[APARTMENT_BOUNDS_HEIGHT])
		return FALSE
	var/list/footprint_lookup = list()
	for(var/turf/current_turf as anything in current_footprint)
		if(!current_turf || QDELETED(current_turf) || footprint_lookup[current_turf])
			return FALSE
		footprint_lookup[current_turf] = TRUE

	var/root_count = length(retained_snapshot.live_roots)
	if(root_count != length(retained_snapshot.objects) \
		|| length(retained_snapshot.live_atoms) != length(retained_snapshot.live_atoms_by_ref) \
		|| length(retained_snapshot.live_atoms) != length(retained_snapshot.live_original_locs_by_ref) \
		|| length(retained_snapshot.live_atoms) != length(retained_snapshot.live_parent_refs_by_ref) \
		|| length(retained_snapshot.live_atoms) != length(retained_snapshot.live_sibling_ordinals_by_ref))
		return FALSE
	var/list/root_lookup = list()
	var/list/expected_unseized_roots = list()
	var/seized_root_count = 0
	var/seizure_suffix_started = FALSE
	for(var/root_index = 1; root_index <= root_count; root_index++)
		var/obj/root = retained_snapshot.live_roots[root_index]
		if(!root || QDELETED(root))
			return FALSE
		var/reference_key = REF(root)
		var/turf/original_turf = retained_snapshot.live_original_locs_by_ref[reference_key]
		if(root_lookup[reference_key] || retained_snapshot.live_atoms_by_ref[reference_key] != root \
			|| !original_turf || QDELETED(original_turf) || !footprint_lookup[original_turf] \
			|| retained_snapshot.live_parent_refs_by_ref[reference_key] != REF(original_turf))
			return FALSE
		root_lookup[reference_key] = root
		var/seized_value = seized_roots_by_ref[reference_key]
		if(!isnull(seized_value))
			if(seized_value != root || !holder || root.loc != holder)
				return FALSE
			seizure_suffix_started = TRUE
			seized_root_count++
			if(require_no_living_mobs_under_seized_roots && length(root.get_all_contents_type(/mob/living)))
				return FALSE
		else
			if(seizure_suffix_started)
				return FALSE
			if(root.loc != original_turf)
				return FALSE
			expected_unseized_roots += root
	if(seized_root_count != length(seized_roots_by_ref))
		return FALSE
	for(var/reference_key in seized_roots_by_ref)
		if(!istext(reference_key) || root_lookup[reference_key] != seized_roots_by_ref[reference_key])
			return FALSE

	var/list/expected_holder_roots = list()
	for(var/root_index = root_count; root_index >= 1; root_index--)
		var/obj/root = retained_snapshot.live_roots[root_index]
		if(seized_roots_by_ref[REF(root)] == root)
			expected_holder_roots += root
	if(holder)
		if(length(holder.contents) != length(expected_holder_roots))
			return FALSE
		for(var/holder_index = 1; holder_index <= length(expected_holder_roots); holder_index++)
			if(holder.contents[holder_index] != expected_holder_roots[holder_index])
				return FALSE

	var/datum/apartment_snapshot/current_snapshot = new
	var/datum/apartment_persistence_budget/budget = new
	var/list/visited = list()
	for(var/root_index = 1; root_index <= root_count; root_index++)
		var/obj/root = retained_snapshot.live_roots[root_index]
		var/reference_key = REF(root)
		var/list/saved_entry = retained_snapshot.objects[root_index]
		if(!islist(saved_entry) \
			|| !isnum(saved_entry["offset_x"]) || saved_entry["offset_x"] != round(saved_entry["offset_x"]) \
			|| saved_entry["offset_x"] < 0 || saved_entry["offset_x"] >= bounds[APARTMENT_BOUNDS_WIDTH] \
			|| !isnum(saved_entry["offset_y"]) || saved_entry["offset_y"] != round(saved_entry["offset_y"]) \
			|| saved_entry["offset_y"] < 0 || saved_entry["offset_y"] >= bounds[APARTMENT_BOUNDS_HEIGHT])
			qdel(current_snapshot)
			return FALSE
		var/root_is_seized = seized_roots_by_ref[reference_key] == root
		var/atom/current_parent = root_is_seized ? holder : retained_snapshot.live_original_locs_by_ref[reference_key]
		var/current_sibling_ordinal = root_is_seized \
			? holder.contents.Find(root) \
			: retained_snapshot.live_sibling_ordinals_by_ref[reference_key]
		var/datum/apartment_persistence_result/object_result = persistence_policy.measure_live_subtree(
			root,
			0,
			TRUE,
			budget,
			visited,
			manifest = current_snapshot,
			manifest_parent = current_parent,
			persistent_sibling_ordinal = current_sibling_ordinal,
		)
		if(object_result.classification != APARTMENT_PERSIST_ALLOWED)
			qdel(current_snapshot)
			return FALSE
		object_result.canonical_entry["offset_x"] = saved_entry["offset_x"]
		object_result.canonical_entry["offset_y"] = saved_entry["offset_y"]
		current_snapshot.objects += list(object_result.canonical_entry)
		current_snapshot.live_roots += root

	var/atom_count = length(retained_snapshot.live_atoms)
	if(!deep_compare_list(current_snapshot.objects, retained_snapshot.objects) \
		|| length(current_snapshot.live_roots) != root_count \
		|| length(current_snapshot.live_atoms) != atom_count \
		|| length(visited) != atom_count \
		|| budget.top_level_count != root_count \
		|| budget.total_count != atom_count)
		qdel(current_snapshot)
		return FALSE
	for(var/atom_index = 1; atom_index <= atom_count; atom_index++)
		var/atom/expected_atom = retained_snapshot.live_atoms[atom_index]
		if(!expected_atom || QDELETED(expected_atom) || current_snapshot.live_atoms[atom_index] != expected_atom)
			qdel(current_snapshot)
			return FALSE
		var/reference_key = REF(expected_atom)
		if(retained_snapshot.live_atoms_by_ref[reference_key] != expected_atom \
			|| current_snapshot.live_atoms_by_ref[reference_key] != expected_atom \
			|| visited[reference_key] != expected_atom)
			qdel(current_snapshot)
			return FALSE
		var/obj/root = root_lookup[reference_key]
		var/root_is_seized = root && seized_roots_by_ref[reference_key] == root
		if(root_is_seized)
			if(expected_atom.loc != holder \
				|| current_snapshot.live_original_locs_by_ref[reference_key] != holder \
				|| current_snapshot.live_parent_refs_by_ref[reference_key] != REF(holder) \
				|| current_snapshot.live_sibling_ordinals_by_ref[reference_key] != holder.contents.Find(root))
				qdel(current_snapshot)
				return FALSE
		else if(expected_atom.loc != retained_snapshot.live_original_locs_by_ref[reference_key] \
			|| current_snapshot.live_original_locs_by_ref[reference_key] != retained_snapshot.live_original_locs_by_ref[reference_key] \
			|| current_snapshot.live_parent_refs_by_ref[reference_key] != retained_snapshot.live_parent_refs_by_ref[reference_key] \
			|| current_snapshot.live_sibling_ordinals_by_ref[reference_key] != retained_snapshot.live_sibling_ordinals_by_ref[reference_key])
			qdel(current_snapshot)
			return FALSE

	var/valid = verify_retained_snapshot_footprint_roots(bounds, expected_unseized_roots)
	if(valid && physical_footprint_unmutated)
		valid = verify_retained_snapshot_finishes_and_environment(bounds, retained_snapshot)
	// Recheck every exact location and the holder's direct reverse order after the final potentially yielding reads.
	if(valid)
		for(var/atom_index = 1; atom_index <= atom_count; atom_index++)
			var/atom/expected_atom = retained_snapshot.live_atoms[atom_index]
			if(!expected_atom || QDELETED(expected_atom))
				valid = FALSE
				break
			var/reference_key = REF(expected_atom)
			var/obj/root = root_lookup[reference_key]
			var/atom/expected_loc = root && seized_roots_by_ref[reference_key] == root \
				? holder \
				: retained_snapshot.live_original_locs_by_ref[reference_key]
			if(expected_atom.loc != expected_loc)
				valid = FALSE
				break
	if(valid && holder)
		if(QDELETED(holder) || !isnull(holder.loc) || length(holder.contents) != length(expected_holder_roots))
			valid = FALSE
		else
			for(var/holder_index = 1; holder_index <= length(expected_holder_roots); holder_index++)
				if(holder.contents[holder_index] != expected_holder_roots[holder_index])
					valid = FALSE
					break
	if(valid && require_no_living_mobs_under_seized_roots)
		for(var/obj/root as anything in expected_holder_roots)
			if(length(root.get_all_contents_type(/mob/living)))
				valid = FALSE
				break
	qdel(current_snapshot)
	return valid

/// Called when an owned apartment's area empties out. District apartments normally remain physically loaded;
/// legacy reservations and explicit district unloads cross the shared guarded save-before-deload boundary.
/datum/controller/subsystem/apartments/proc/reset_owned_apartment(area/misc/condo/current_area, atom/movable/gone, force_unload = FALSE)
	var/ckey = current_area.owner_ckey
	var/slot_index = current_area.owner_slot_index
	var/key = owner_key(ckey, slot_index)
	log_game("[gone] has left owned apartment ([ckey]::[slot_index])")
	if(current_area.owning_slot && !force_unload)
		if(!flush_apartment_checkpoint(key, "empty_owned_apartment", TRUE, TRUE))
			return FALSE
		current_area.eject_blacklisted_items(get_turf(gone) || get_turf(current_area))
		return TRUE
	var/success = save_and_unload_loaded_apartment(ckey, slot_index, "empty_owned_apartment")
	if(!success)
		log_runtime("Apartment ([key]) remained loaded because its empty-area checkpoint failed.")
	return success

/// Immutable preflight result for one unload transaction. No physical or metadata mutation occurs while this is
/// built, so every controllable failure is known before occupants move or the protected shell changes.
/datum/apartment_physical_unload_plan
	var/datum/weakref/container_ref
	var/mode
	var/list/footprint_turfs
	var/datum/map_template/condo/old_template
	var/turf/old_bottom_left
	var/list/authenticated_rollback_record
	var/datum/map_template/condo/vacant_template
	var/turf/vacant_bottom_left
	var/list/vacant_footprint
	var/retire_layout_after = FALSE

/datum/apartment_physical_unload_plan/Destroy()
	container_ref = null
	footprint_turfs = null
	old_template = null
	old_bottom_left = null
	authenticated_rollback_record = null
	vacant_template = null
	vacant_bottom_left = null
	vacant_footprint = null
	return ..()

/// Exact set equality for two bounded turf footprints.
/proc/apartment_same_turf_footprint(list/first, list/second)
	if(length(first) != length(second))
		return FALSE
	var/list/lookup = list()
	for(var/turf/current as anything in first)
		if(!current)
			return FALSE
		lookup[current] = TRUE
	for(var/turf/current as anything in second)
		if(!lookup[current])
			return FALSE
	return TRUE

/// Fail-closed recursive living check used immediately before every apartment-owned destructive turf clear.
/// The destination barrier covers supported movement funnels; this remains the last defense against raw loc
/// assignment and initialization paths that cannot be cancelled before the atom exists.
/proc/apartment_footprint_contains_living(list/turf/turfs)
	if(!islist(turfs))
		return TRUE
	for(var/turf/current as anything in turfs)
		if(!current || length(current.get_all_contents_type(/mob/living)))
			return TRUE
	return FALSE

/// District vacant-shell rollback consumes only the transaction-retained authenticated snapshot; it never accepts
/// a free-standing record or rereads a later content-store view. The plan freezes another independent copy before
/// any physical preflight can yield.
/datum/controller/subsystem/apartments/proc/build_apartment_physical_unload_plan(
	datum/container,
	district_clear_only = FALSE,
	datum/apartment_snapshot/retained_snapshot,
)
	if(!container || QDELETED(container))
		return null
	var/list/bounds = resolve_apartment_bounds(container)
	var/list/current_footprint = bounds?[APARTMENT_BOUNDS_TURFS]
	if(!length(current_footprint))
		return null
	var/datum/apartment_physical_unload_plan/plan = new
	plan.container_ref = WEAKREF(container)
	plan.footprint_turfs = current_footprint.Copy()
	var/datum/apartment_layout_policy/current_layout = get_apartment_layout(container)
	if(!current_layout?.validate_structural_floors() || !validate_apartment_shell_objects(container, current_footprint))
		qdel(plan)
		return null
	if(district_clear_only)
		if(!istype(container, /datum/district_slot))
			qdel(plan)
			return null
		plan.mode = "district_external_clear"
		plan.retire_layout_after = TRUE
		return plan
	if(!istype(container, /datum/district_slot))
		plan.mode = "legacy_release"
		plan.retire_layout_after = TRUE
		return plan

	var/datum/district_slot/slot = container
	plan.old_template = slot.loaded_template
	plan.old_bottom_left = bounds[APARTMENT_BOUNDS_BOTTOM_LEFT]
	var/list/retained_rollback_record = retained_snapshot?.build_authenticated_rollback_record(
		retained_snapshot.authenticated_authority,
		content_store,
	)
	var/list/frozen_rollback_record = islist(retained_rollback_record) \
		? safe_json_decode(json_encode(retained_rollback_record, JSON_PRETTY_PRINT)) \
		: null
	if(!plan.old_template || !plan.old_bottom_left || !islist(frozen_rollback_record) \
		|| !deep_compare_list(frozen_rollback_record, retained_rollback_record) \
		|| frozen_rollback_record["content_available"] != TRUE \
		|| !("content_recovered_previous" in frozen_rollback_record) \
		|| frozen_rollback_record["content_recovered_previous"] != FALSE \
		|| frozen_rollback_record["has_saved_contents"] != TRUE \
		|| !isnum(frozen_rollback_record["current_generation"]) \
		|| frozen_rollback_record["current_generation"] != round(frozen_rollback_record["current_generation"]) \
		|| frozen_rollback_record["current_generation"] < 1 \
		|| frozen_rollback_record["contents_version"] != frozen_rollback_record["current_generation"] \
		|| frozen_rollback_record["owner_ckey"] != ckey(slot.owner_ckey) \
		|| frozen_rollback_record["owner_slot_index"] != slot.owner_slot_index \
		|| frozen_rollback_record["district_id"] != slot.block_instance?.district_id \
		|| frozen_rollback_record["block_instance_id"] != slot.block_instance?.block_instance_id \
		|| frozen_rollback_record["district_slot_index"] != slot.slot_index \
		|| SScondos.condo_templates[frozen_rollback_record["template_key"]] != plan.old_template \
		|| !islist(frozen_rollback_record["objects"]) \
		|| !islist(frozen_rollback_record["turfs"]) \
		|| !islist(frozen_rollback_record[APARTMENT_RECORD_ENVIRONMENT]))
		qdel(plan)
		return null
	plan.authenticated_rollback_record = frozen_rollback_record
	var/datum/district_definition/definition = SSdistricts.district_definitions[slot.block_instance?.district_id]
	var/datum/map_template/condo/vacant_template = definition?.resolve_vacant_template_for_room_type(slot.room_type)
	var/turf/vacant_bottom_left = vacant_template ? solve_interior_bottom_left(slot, vacant_template) : null
	var/list/vacant_footprint = vacant_bottom_left ? predicted_footprint_at(vacant_bottom_left, vacant_template) : null
	if(!vacant_template || !vacant_bottom_left || !apartment_same_turf_footprint(current_footprint, vacant_footprint))
		qdel(plan)
		return null
	plan.mode = "district_vacant_shell"
	plan.vacant_template = vacant_template
	plan.vacant_bottom_left = vacant_bottom_left
	plan.vacant_footprint = vacant_footprint
	return plan

/// Removes runtime persistence/admission tracking only after the physical phase has succeeded. A vacant district
/// shell keeps its newly captured layout and shell-object protection; released/whole-district footprints do not.
/datum/controller/subsystem/apartments/proc/detach_apartment_runtime_tracking(datum/container, datum/apartment_physical_unload_plan/plan)
	if(!container || QDELETED(container) || plan?.container_ref?.resolve() != container)
		return FALSE
	detach_apartment_persistence_trackers(container)
	if(istype(container, /datum/district_slot))
		unregister_slot_cap_signals(container)
	else
		var/datum/turf_reservation/condo/reservation = container
		unregister_condo_cap_signals(reservation.reserved_turfs)
	if(plan.retire_layout_after)
		detach_apartment_layout(container)
		detach_apartment_shell_objects(container)
	return TRUE

/// Legacy reservations must be physically reduced to their release turf while the old layout is still live.
/// The metadata tail then performs its guarded synchronous Release() while the owner publication is still intact.
/datum/controller/subsystem/apartments/proc/replace_legacy_footprint_for_unload(
	datum/turf_reservation/condo/reservation,
	list/footprint_turfs,
	datum/apartment_living_arrival_barrier/living_arrival_barrier,
)
	if(!istype(reservation) || !length(footprint_turfs) || !ispath(reservation.turf_type, /turf) \
		|| apartment_footprint_contains_living(footprint_turfs) \
		|| living_arrival_barrier?.footprint_is_ready(footprint_turfs) != TRUE)
		return FALSE
	condo_atmos_prepass(footprint_turfs)
	condo_clear_turf_self_registrations(footprint_turfs)
	var/turf/footprint_origin = get_apartment_bottom_left(reservation)
	var/origin_x = footprint_origin?.x
	var/origin_y = footprint_origin?.y
	var/mutated = FALSE
	for(var/turf/current_turf as anything in footprint_turfs)
		if(!current_turf || length(current_turf.get_all_contents_type(/mob/living)))
			if(mutated)
				reservation.quarantined = TRUE
				reservation.quarantine_reason = APARTMENT_UNLOAD_FAILURE_PHYSICAL
			return FALSE
		var/x = current_turf.x
		var/y = current_turf.y
		var/z = current_turf.z
		var/old_turf_type = current_turf.type
		var/list/retired_shell_parents = get_apartment_shell_objects_at_turf(reservation, current_turf)
		retire_apartment_shell_components_at_turf(reservation, current_turf)
		var/clear_succeeded = !!current_turf.empty(
			reservation.turf_type,
			reservation.turf_type_is_baseturf ? reservation.turf_type : null,
			flags = CHANGETURF_INHERIT_AIR | CHANGETURF_INHERIT_MOUNTS | CHANGETURF_IGNORE_APARTMENT_SHELL,
			clear_guard = living_arrival_barrier,
		)
		mutated = TRUE
		var/turf/replaced = locate(x, y, z)
		var/coordinate_cleared = clear_succeeded && replaced \
			&& replaced.type == reservation.turf_type \
			&& !length(replaced.get_all_contents_type(/mob/living))
		if(coordinate_cleared)
			for(var/obj/remaining as anything in replaced)
				if(!QDELETED(remaining))
					coordinate_cleared = FALSE
					break
		if(!coordinate_cleared)
			var/list/remaining_types = list()
			var/remaining_count = 0
			if(replaced)
				for(var/obj/remaining as anything in replaced)
					if(QDELETED(remaining))
						continue
					remaining_count++
					if(length(remaining_types) < 8)
						remaining_types += "[remaining.type]"
			var/target_index = living_arrival_barrier?.next_delete_target_index
			var/target_count = length(living_arrival_barrier?.prepared_delete_targets)
			var/atom/movable/next_target = target_index >= 1 && target_index <= target_count \
				? living_arrival_barrier.prepared_delete_targets[target_index] : null
			var/offset_x = isnum(origin_x) ? x - origin_x : "unknown"
			var/offset_y = isnum(origin_y) ? y - origin_y : "unknown"
			var/replacement_type = replaced ? "[replaced.type]" : "null"
			var/guard_reason = living_arrival_barrier?.violation_reason || "none"
			var/target_type = next_target ? "[next_target.type]" : "null"
			var/remaining_type_text = remaining_types.Join(",")
			var/sample_truncated = remaining_count > length(remaining_types)
			log_runtime("Apartment legacy physical clear failed at offset ([offset_x],[offset_y]) ([x],[y],[z]): old=[old_turf_type], new=[replacement_type], clear=[clear_succeeded], guard=[guard_reason], target=[target_index]/[target_count] [target_type], remaining=[remaining_count] ([remaining_type_text]), truncated=[sample_truncated].")
			var/recaptured = recapture_apartment_shell_objects_at_turf(reservation, replaced || current_turf, retired_shell_parents)
			reservation.quarantined = TRUE
			reservation.quarantine_reason = recaptured ? APARTMENT_UNLOAD_FAILURE_PHYSICAL : APARTMENT_UNLOAD_FAILURE_PROTECTION
			if(!recaptured)
				log_runtime("Legacy apartment reservation failed to recapture a surviving shell object after coordinate replacement failed; landing remains quarantined.")
			return FALSE
	return living_arrival_barrier.footprint_is_ready(footprint_turfs) == TRUE

/datum/apartment_protected_template_load
	var/list/bounds
	var/list/created_atoms = list()
	var/list/shell_components
	var/mutated = FALSE
	var/phase

/datum/apartment_protected_template_load/Destroy()
	bounds = null
	created_atoms = null
	shell_components = null
	return ..()

/// Server-owned authority for one district-slot template footprint. A first owner has no slot-level physical
/// metadata yet: its mapped vacant shell still belongs to the containing block. That ownership is transferred only
/// after every configured-template and live-block geometry check succeeds, and can be restored until load mutates.
/datum/apartment_slot_load_footprint_authority
	var/list/footprint_turfs
	var/turf/bottom_left
	var/initial_handoff = FALSE
	var/datum/weakref/block_instance_ref
	var/list/original_block_shell_components

/datum/apartment_slot_load_footprint_authority/Destroy()
	footprint_turfs = null
	bottom_left = null
	block_instance_ref = null
	original_block_shell_components = null
	return ..()

/// Immutable owner/authority tuple captured immediately before a yielding apartment template load. Every field is
/// a scalar copy except weak runtime identities; no backing authority list is retained across the yield.
/datum/apartment_load_authority_token
	var/owner_key
	var/owner_ckey
	var/owner_slot_index
	var/authority_load_status
	/// Immutable complete copy of the structurally validated private authority at acquisition time.
	var/list/authority_snapshot
	var/authority_schema_version
	var/generation_counter
	var/current_generation
	var/current_sha256
	var/has_saved_contents
	var/template_key
	var/district_id
	var/block_instance_id
	var/district_slot_index
	var/datum/weakref/database_ref
	var/datum/weakref/container_ref
	var/datum/weakref/save_state_ref
	var/save_state_generation
	var/expected_active = FALSE

/datum/apartment_load_authority_token/Destroy()
	authority_snapshot = null
	database_ref = null
	container_ref = null
	save_state_ref = null
	return ..()

/// A failure-only physical authority which strongly retains the map loader's exact evidence and, for an embedded
/// district slot, the exact pre-existing permanent architecture graph. It delegates every destructive operation to
/// the ordinary living-arrival barrier; the extra phase bookkeeping only lets turf.empty() leave authenticated
/// permanent identities in place without treating a same-type substitute as equivalent.
/datum/apartment_failed_load_cleanup_barrier
	parent_type = /datum/apartment_living_arrival_barrier
	var/list/atom/movable/cleanup_roots = list()
	var/list/cleanup_root_lookup = list()
	var/list/atom/movable/preserved_targets = list()
	var/list/preserved_target_locs = list()
	var/list/active_full_delete_targets
	var/list/active_filtered_delete_targets
	var/active_full_delete_index = 0

/datum/apartment_failed_load_cleanup_barrier/New(
	list/turf/turfs,
	list/created_or_observed_roots,
	preserve_district_architecture = FALSE,
	turf/preferred_destination,
)
	. = ..(turfs, preferred_destination)
	if(islist(created_or_observed_roots))
		for(var/entry as anything in created_or_observed_roots)
			if(!ismovable(entry))
				continue
			var/atom/movable/root = entry
			if(!cleanup_root_lookup[root])
				cleanup_roots += root
				cleanup_root_lookup[root] = TRUE
	if(!preserve_district_architecture)
		return
	for(var/turf/target_turf as anything in guarded_turfs)
		for(var/obj/architecture as anything in target_turf)
			if(!is_district_block_architecture(architecture) || cleanup_graph_contains(architecture))
				continue
			capture_preserved_graph(architecture)

/datum/apartment_failed_load_cleanup_barrier/Destroy()
	. = ..()
	if(. == QDEL_HINT_LETMELIVE)
		return .
	cleanup_roots = null
	cleanup_root_lookup = null
	preserved_targets = null
	preserved_target_locs = null
	active_full_delete_targets = null
	active_filtered_delete_targets = null
	active_full_delete_index = 0
	return .

/datum/apartment_failed_load_cleanup_barrier/reset_turf_phase()
	. = ..()
	active_full_delete_targets = null
	active_filtered_delete_targets = null
	active_full_delete_index = 0

/datum/apartment_failed_load_cleanup_barrier/proc/cleanup_evidence_is_intact()
	if(!islist(cleanup_roots) || !islist(cleanup_root_lookup) \
		|| length(cleanup_roots) != length(cleanup_root_lookup))
		return FALSE
	for(var/atom/movable/root as anything in cleanup_roots)
		if(!root || cleanup_root_lookup[root] != TRUE)
			return FALSE
	return TRUE

/datum/apartment_failed_load_cleanup_barrier/proc/cleanup_graph_contains(atom/movable/target)
	var/atom/movable/cursor = target
	var/list/visited = list()
	while(ismovable(cursor) && !visited[cursor])
		if(cleanup_root_lookup[cursor] == TRUE)
			return TRUE
		visited[cursor] = TRUE
		cursor = ismovable(cursor.loc) ? cursor.loc : null
	return FALSE

/datum/apartment_failed_load_cleanup_barrier/proc/capture_preserved_graph(atom/movable/root)
	var/list/graph = list(root)
	graph += root.get_all_contents()
	for(var/entry as anything in graph)
		if(!ismovable(entry))
			continue
		var/atom/movable/target = entry
		if(isliving(target) || cleanup_graph_contains(target) || preserved_target_locs[target])
			continue
		preserved_targets += target
		var/turf/target_turf = get_turf(target)
		// ChangeTurf replaces the turf datum beneath top-level architecture. Preserve its exact coordinate while
		// descendants remain bound to their exact pre-existing movable parent identity.
		preserved_target_locs[target] = ismovable(target.loc) \
			? target.loc \
			: "[target_turf?.x],[target_turf?.y],[target_turf?.z]"

/datum/apartment_failed_load_cleanup_barrier/proc/preserved_target_is_in_exact_place(atom/movable/target)
	if(!target || QDELETED(target) || !preserved_target_locs[target])
		return FALSE
	var/expected_loc = preserved_target_locs[target]
	if(ismovable(expected_loc))
		return target.loc == expected_loc
	var/turf/current_turf = get_turf(target)
	return istext(expected_loc) && current_turf \
		&& expected_loc == "[current_turf.x],[current_turf.y],[current_turf.z]"

/datum/apartment_failed_load_cleanup_barrier/proc/cleanup_roots_are_contained(list/turf/exact_footprint)
	if(!cleanup_evidence_is_intact() || !islist(exact_footprint) || !length(exact_footprint))
		return FALSE
	var/list/footprint_lookup = list()
	for(var/turf/target as anything in exact_footprint)
		if(!target || footprint_lookup[target])
			return FALSE
		footprint_lookup[target] = TRUE
	for(var/atom/movable/root as anything in cleanup_roots)
		if(!QDELETED(root) && !footprint_lookup[get_turf(root)])
			return FALSE
	return TRUE

/// turf.empty() deliberately excludes these engine-owned identities. Refuse the transaction up front if a live
/// loader root, one of its movable parents, or any living graph could evade the guarded deletion enumeration.
/datum/apartment_failed_load_cleanup_barrier/proc/cleanup_roots_are_guard_clearable()
	var/static/list/ignored_cleanup_contents = typecacheof(list(/mob/dead, /obj/effect/landmark, /obj/docking_port))
	if(!cleanup_evidence_is_intact())
		return FALSE
	for(var/atom/movable/root as anything in cleanup_roots)
		if(QDELETED(root))
			continue
		if(apartment_arrival_contains_living(root))
			return FALSE
		var/atom/movable/cursor = root
		var/list/visited = list()
		while(ismovable(cursor) && !visited[cursor])
			if(ignored_cleanup_contents[cursor.type])
				return FALSE
			visited[cursor] = TRUE
			cursor = ismovable(cursor.loc) ? cursor.loc : null
	return TRUE

/datum/apartment_failed_load_cleanup_barrier/proc/cleanup_roots_are_deleted()
	if(!cleanup_evidence_is_intact())
		return FALSE
	for(var/atom/movable/root as anything in cleanup_roots)
		if(!QDELETED(root))
			return FALSE
	return TRUE

/datum/apartment_failed_load_cleanup_barrier/proc/preserved_state_is_exact()
	if(!islist(preserved_targets) || !islist(preserved_target_locs) \
		|| length(preserved_targets) != length(preserved_target_locs))
		return FALSE
	for(var/atom/movable/target as anything in preserved_targets)
		if(!preserved_target_is_in_exact_place(target))
			return FALSE
	// A new same-type door/mailbox/fan is debris, not a substitute for the captured permanent identity.
	for(var/turf/target_turf as anything in guarded_turfs)
		for(var/obj/architecture as anything in target_turf.get_all_contents())
			if(is_district_block_architecture(architecture) \
				&& !cleanup_graph_contains(architecture) \
				&& !preserved_target_locs[architecture])
				return FALSE
	return TRUE

/datum/apartment_failed_load_cleanup_barrier/proc/coordinate_has_only_expected_survivors(turf/target_turf)
	var/static/list/ignored_cleanup_contents = typecacheof(list(/mob/dead, /obj/effect/landmark, /obj/docking_port))
	for(var/atom/movable/remaining as anything in target_turf.get_all_contents())
		// get_all_contents includes its root. The queried coordinate is not undeleted movable debris.
		if(remaining == target_turf)
			continue
		if(QDELETED(remaining) || ignored_cleanup_contents[remaining.type])
			continue
		if(preserved_target_is_in_exact_place(remaining))
			continue
		return FALSE
	return TRUE

/datum/apartment_failed_load_cleanup_barrier/is_intact(
	list/turf/expected_footprint,
	require_sealed = FALSE,
	scan_for_living = require_sealed,
)
	return ..(expected_footprint, require_sealed, scan_for_living) \
		&& cleanup_evidence_is_intact() && preserved_state_is_exact()

/datum/apartment_failed_load_cleanup_barrier/prepare_turf(turf/target_turf, list/deletion_targets, list/auxiliary_owners)
	if(active_full_delete_targets || !islist(deletion_targets) || !preserved_state_is_exact())
		violation_reason ||= "failed_load_prepare_invalid"
		return FALSE
	var/list/filtered_targets = list()
	for(var/atom/movable/target as anything in deletion_targets)
		if(preserved_target_locs[target])
			if(!preserved_target_is_in_exact_place(target))
				violation_reason ||= "failed_load_preserved_target_invalid"
				return FALSE
			continue
		filtered_targets += target
	active_full_delete_targets = deletion_targets.Copy()
	active_filtered_delete_targets = filtered_targets.Copy()
	active_full_delete_index = 1
	if(..(target_turf, filtered_targets, auxiliary_owners) == TRUE)
		return TRUE
	reset_turf_phase()
	return FALSE

/datum/apartment_failed_load_cleanup_barrier/delete_target(turf/target_turf, atom/movable/target)
	if(!islist(active_full_delete_targets) || active_full_delete_index <= 0 \
		|| active_full_delete_index > length(active_full_delete_targets) \
		|| active_full_delete_targets[active_full_delete_index] != target)
		violation_reason ||= "failed_load_delete_order_invalid"
		return FALSE
	if(preserved_target_locs[target])
		if(!preserved_target_is_in_exact_place(target) || !is_continuation_intact(TRUE))
			violation_reason ||= "failed_load_preserved_target_changed"
			return FALSE
		active_full_delete_index++
		return TRUE
	if(..(target_turf, target) != TRUE)
		return FALSE
	active_full_delete_index++
	return TRUE

/datum/apartment_failed_load_cleanup_barrier/finish_turf(turf/target_turf, list/deletion_targets)
	if(!islist(deletion_targets) || !islist(active_full_delete_targets) \
		|| length(deletion_targets) != length(active_full_delete_targets) \
		|| active_full_delete_index != length(active_full_delete_targets) + 1)
		violation_reason ||= "failed_load_finish_invalid"
		return FALSE
	for(var/index in 1 to length(deletion_targets))
		if(deletion_targets[index] != active_full_delete_targets[index])
			violation_reason ||= "failed_load_finish_order_invalid"
			return FALSE
	var/list/filtered_targets = active_filtered_delete_targets.Copy()
	if(..(target_turf, filtered_targets) != TRUE)
		return FALSE
	if(!preserved_state_is_exact())
		violation_reason ||= "failed_load_preserved_graph_changed"
		return FALSE
	return TRUE

/datum/apartment_failed_load_cleanup_barrier/retire_after_success(list/turf/expected_footprint)
	if(active_full_delete_targets || active_filtered_delete_targets || active_full_delete_index \
		|| !cleanup_roots_are_deleted() || !preserved_state_is_exact())
		return FALSE
	return ..()

/// Removes only capture-window ownership. Exact loader-created and observed roots stay strongly carried in the
/// caller's list until a full-footprint barrier delegates their deletion to guarded turf.empty()/Release().
/datum/controller/subsystem/apartments/proc/cleanup_failed_protected_template_load(datum/apartment_shell_capture_window/window, list/created_atoms)
	if(!islist(created_atoms))
		created_atoms = list()
	for(var/obj/observed as anything in window?.observed_shell_objects)
		created_atoms |= observed
	window?.rollback()
	return created_atoms

/// Retires a completed capture that has not transferred ownership to a slot. Once install begins, this proc must
/// not run: the slot-owned rollback/quarantine path is the only owner allowed to retire those components/roots.
/datum/controller/subsystem/apartments/proc/discard_uninstalled_protected_template_load(datum/apartment_protected_template_load/result)
	if(!result || result.phase != APARTMENT_PROTECTED_LOAD_LOADED_NOT_INSTALLED)
		return FALSE
	detach_apartment_shell_component_list(result.shell_components)
	result.shell_components = null
	result.created_atoms = cleanup_failed_protected_template_load(null, result.created_atoms)
	result.phase = null
	return TRUE

/// Retires an unpublished legacy reservation only through its secure Release transaction. The outer failure barrier
/// is acquired before any installed protection is detached; the reservation's own independently-created inner guard
/// then owns every actual qdel while the outer token blocks arrivals throughout the whole handoff.
/datum/controller/subsystem/apartments/proc/release_staged_legacy_reservation(
	datum/turf_reservation/condo/reservation,
	context,
	list/cleanup_roots,
	datum/apartment_protected_template_load/installed_result,
)
	if(!reservation || QDELETED(reservation))
		return FALSE
	if(installed_result && installed_result.phase != APARTMENT_PROTECTED_LOAD_INSTALLED_SLOT_OWNED)
		return FALSE
	var/list/turf/frozen_union = list()
	frozen_union += reservation.reserved_turfs
	frozen_union += reservation.cordon_turfs
	var/list/turf/root_footprint = reservation.reserved_turfs.Copy()
	var/datum/apartment_failed_load_cleanup_barrier/barrier = new(
		frozen_union,
		cleanup_roots,
		FALSE,
		resolve_apartment_exterior_turf(reservation),
	)
	var/barrier_ready = barrier.matches_footprint(frozen_union) \
		&& barrier.cleanup_roots_are_contained(root_footprint) \
		&& barrier.cleanup_roots_are_guard_clearable() \
		&& evacuate_reservation_occupants(frozen_union, extra_barriers = list(barrier)) \
		&& barrier.cleanup_roots_are_contained(root_footprint) \
		&& barrier.seal_after_evacuation(frozen_union) \
		&& barrier.footprint_is_ready(frozen_union)
	if(!barrier_ready)
		barrier.violation_reason ||= "failed_legacy_cleanup_preflight"
		reservation.quarantined = TRUE
		reservation.quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_PHYSICAL
		retain_unresolved_living_arrival_barrier(barrier, frozen_union, context)
		log_runtime("An unpublished legacy apartment reservation remained withheld during '[context || "staged_cleanup"]'; its failed-load roots did not pass exact guarded containment.")
		return FALSE

	if(installed_result)
		detach_apartment_layout(reservation)
		detach_apartment_shell_objects(reservation)
		installed_result.phase = null
	if(release_and_qdel_turf_reservation(reservation) \
		&& barrier.cleanup_roots_are_deleted() \
		&& barrier.retire_after_success(frozen_union) == TRUE)
		qdel(barrier)
		return !!QDELETED(barrier)
	barrier.violation_reason ||= "failed_legacy_cleanup_release"
	if(reservation && !QDELETED(reservation))
		reservation.quarantined = TRUE
		reservation.quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_PHYSICAL
	retain_unresolved_living_arrival_barrier(barrier, frozen_union, context)
	log_runtime("An unpublished legacy apartment reservation remained withheld during '[context || "staged_cleanup"]'; administrator recovery is required.")
	return FALSE

/// Legacy reservations remain isolated until publication, so after install this helper is their sole cleanup
/// owner: detach protection first, then delete the exact staged roots and reservation exactly once.
/datum/controller/subsystem/apartments/proc/discard_installed_legacy_template_load(
	datum/turf_reservation/condo/reservation,
	datum/apartment_protected_template_load/result,
)
	if(!reservation || !result || result.phase != APARTMENT_PROTECTED_LOAD_INSTALLED_SLOT_OWNED)
		return FALSE
	result.created_atoms = cleanup_failed_protected_template_load(null, result.created_atoms)
	if(reservation.mailbox)
		result.created_atoms |= reservation.mailbox
	return release_staged_legacy_reservation(reservation, "installed_template_cleanup", result.created_atoms, result)

/// A successful load may relinquish its temporary arrival window only after the final full scan and immediately
/// before no-yield publication. Any refusal remains registered and discoverable for administrator recovery.
/datum/controller/subsystem/apartments/proc/retire_successful_apartment_load_window(
	datum/apartment_living_arrival_barrier/living_only/load_window,
	list/turf/footprint,
	reason,
)
	SHOULD_NOT_SLEEP(TRUE)
	if(load_window?.retire_load_window_after_success(footprint) != TRUE)
		retain_unresolved_living_arrival_barrier(load_window, footprint, reason)
		return FALSE
	qdel(load_window)
	return !!QDELETED(load_window)

/// Failure cleanup runs under its own newly-created EXCLUSIVE guard while this window continues blocking arrivals.
/// Release the weaker window only after that cleanup proves the footprint canonical; otherwise retain both guards.
/datum/controller/subsystem/apartments/proc/resolve_failed_apartment_load_window(
	datum/apartment_living_arrival_barrier/living_only/load_window,
	list/turf/footprint,
	physical_cleanup_succeeded,
	reason,
)
	SHOULD_NOT_SLEEP(TRUE)
	if(!load_window || QDELETED(load_window))
		return FALSE
	if(!physical_cleanup_succeeded)
		retain_unresolved_living_arrival_barrier(load_window, footprint, reason)
		return FALSE
	// The exclusive cleanup barrier already proved that no living identity or loader root remains. A poisoned load
	// window cannot use its success API, but its hooks can now be removed without reopening a destructive phase.
	unresolved_living_arrival_barriers -= load_window
	load_window.release()
	qdel(load_window)
	return !!QDELETED(load_window)

/// Single failure owner for an unpublished floating-apartment load. The LIVING_ONLY window remains active while
/// capture ownership is retired and the independently guarded reservation Release() proves the footprint canonical.
/datum/controller/subsystem/apartments/proc/contain_failed_legacy_apartment_load(
	datum/turf_reservation/condo/reservation,
	datum/apartment_protected_template_load/result,
	datum/apartment_shell_capture_window/capture_window,
	datum/apartment_living_arrival_barrier/living_only/load_window,
	list/turf/footprint,
	reason,
	runtime_tracking_started = FALSE,
)
	if(!reservation || !result || !load_window || !length(footprint))
		return FALSE
	if(runtime_tracking_started)
		clear_apartment_save_state(reservation)
		unregister_condo_cap_signals(reservation.reserved_turfs)
	var/cleanup_succeeded = FALSE
	switch(result.phase)
		if(APARTMENT_PROTECTED_LOAD_CAPTURE_OPEN)
			result.created_atoms = cleanup_failed_protected_template_load(capture_window, result.created_atoms)
			result.phase = null
			qdel(capture_window)
			cleanup_succeeded = release_staged_legacy_reservation(reservation, reason, result.created_atoms)
		if(APARTMENT_PROTECTED_LOAD_LOADED_NOT_INSTALLED)
			if(discard_uninstalled_protected_template_load(result))
				cleanup_succeeded = release_staged_legacy_reservation(reservation, reason, result.created_atoms)
		if(APARTMENT_PROTECTED_LOAD_INSTALLED_SLOT_OWNED)
			cleanup_succeeded = discard_installed_legacy_template_load(reservation, result)
		else
			qdel(capture_window)
			cleanup_succeeded = release_staged_legacy_reservation(reservation, reason, result.created_atoms)
	if(!cleanup_succeeded && reservation && !QDELETED(reservation))
		reservation.quarantined = TRUE
		reservation.quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_PHYSICAL
	resolve_failed_apartment_load_window(load_window, footprint, cleanup_succeeded, reason)
	return cleanup_succeeded

/// Loads a slot template while a turf-local capture window protects shell objects as Initialize() creates them.
/// The only protection suspension is the explicitly synchronous rotate_loaded_interior() call and its rebase.
/datum/controller/subsystem/apartments/proc/load_protected_slot_template(
	datum/district_slot/slot,
	datum/map_template/condo/template,
	turf/bottom_left,
	list/footprint,
	datum/apartment_protected_template_load/result,
	datum/apartment_living_arrival_barrier/living_only/load_window,
)
	if(!slot || !template || !bottom_left || !length(footprint) || !result \
		|| load_window?.load_window_is_safe(footprint) != TRUE)
		return FALSE
	// A loaded owned slot already has its live-cap initialization listener on these turfs. The capture listener must
	// run first: otherwise the cap sees a just-initialized vacant-shell object while unload_in_progress is TRUE and
	// ejects it before protection can attach. Re-registering the cap after the capture window preserves rejection of
	// every ordinary arrival while giving authenticated runtime architecture the established first-listener order.
	var/reorder_cap_signals = length(slot.cap_signal_turfs)
	if(reorder_cap_signals)
		unregister_slot_cap_signals(slot)
	var/datum/apartment_shell_capture_window/window = begin_apartment_shell_capture_window(footprint)
	if(reorder_cap_signals)
		register_slot_cap_signals(slot)
	if(!window)
		return FALSE
	result.phase = APARTMENT_PROTECTED_LOAD_CAPTURE_OPEN
	result.created_atoms = list()
	result.mutated = TRUE
	result.bounds = load_condo_template(
		template,
		bottom_left,
		centered = FALSE,
		created_atoms = result.created_atoms,
		trusted_apartment_turf_change = TRUE,
	)
	// First instruction after the yielding loader: raw loc writes bypass signals, so scan before consuming or
	// installing any returned object. The window remains active for the caller's later restore/publication phases.
	if(load_window.load_window_is_safe(footprint) != TRUE || !result.bounds)
		result.created_atoms = cleanup_failed_protected_template_load(window, result.created_atoms)
		result.phase = null
		qdel(window)
		return FALSE
	consume_entrance_marker(result.bounds)
	if(load_window.load_window_is_safe(footprint) != TRUE || !window.begin_synchronous_rebase())
		result.created_atoms = cleanup_failed_protected_template_load(window, result.created_atoms)
		result.phase = null
		qdel(window)
		return FALSE
	// No CHECK_TICK and no sleeping calls are permitted between these two capture-window methods.
	rotate_loaded_interior(slot, result.bounds, template, trusted_apartment_turf_change = TRUE)
	if(!window.end_synchronous_rebase() || load_window.load_window_is_safe(footprint) != TRUE)
		result.created_atoms = cleanup_failed_protected_template_load(window, result.created_atoms)
		result.phase = null
		qdel(window)
		return FALSE
	result.shell_components = window.finish(result.created_atoms)
	if(isnull(result.shell_components))
		result.created_atoms = cleanup_failed_protected_template_load(window, result.created_atoms)
		result.phase = null
		qdel(window)
		return FALSE
	if(load_window.load_window_is_safe(footprint) != TRUE)
		detach_apartment_shell_component_list(result.shell_components)
		result.shell_components = null
		result.created_atoms = cleanup_failed_protected_template_load(null, result.created_atoms)
		result.phase = null
		qdel(window)
		return FALSE
	result.phase = APARTMENT_PROTECTED_LOAD_LOADED_NOT_INSTALLED
	qdel(window)
	return TRUE

/datum/controller/subsystem/apartments/proc/install_loaded_slot_template_layout(
	datum/district_slot/slot,
	datum/map_template/condo/template,
	datum/apartment_protected_template_load/result,
	list/old_shell_components,
)
	if(!slot || !template || !result?.bounds || isnull(result.shell_components))
		return FALSE
	slot.bottom_left = locate(result.bounds[MAP_MINX], result.bounds[MAP_MINY], result.bounds[MAP_MINZ])
	slot.loaded_template = template
	refresh_slot_footprint_turfs(slot)
	condo_rederive_baseturfs(slot.footprint_turfs)
	if(!capture_apartment_layout(slot))
		detach_apartment_shell_component_list(result.shell_components)
		result.shell_components = null
		return FALSE
	slot.apartment_shell_components = result.shell_components
	result.shell_components = null
	result.phase = APARTMENT_PROTECTED_LOAD_INSTALLED_SLOT_OWNED
	// turf.empty(force=TRUE) still honors COMSIG_PREQDELETED, so protected old doors/windows survive the template
	// overlay. Retire and delete exactly those old parents only after the replacement shell and layout validate.
	var/list/replacement_parents = list()
	for(var/datum/component/apartment_shell_protection/replacement as anything in slot.apartment_shell_components)
		if(replacement?.parent)
			replacement_parents[replacement.parent] = TRUE
	var/list/retired_parents = list()
	for(var/datum/component/apartment_shell_protection/old_protection as anything in old_shell_components)
		if(old_protection in slot.apartment_shell_components)
			continue
		var/obj/old_parent = old_protection?.parent
		if(old_parent && !replacement_parents[old_parent] && !is_district_block_architecture(old_parent))
			retired_parents |= old_parent
		qdel(old_protection)
	for(var/obj/old_parent as anything in retired_parents)
		if(!QDELETED(old_parent))
			qdel(old_parent)
	var/list/surviving_old_parents = list()
	for(var/obj/old_parent as anything in retired_parents)
		if(!QDELETED(old_parent))
			surviving_old_parents += old_parent
	if(length(surviving_old_parents))
		// A second pre-qdel blocker kept an old parent alive. Do not accept an ordinary duplicate handoff: remove
		// replacement ownership so the caller can clean it, then protect the exact survivors for rollback/quarantine.
		detach_apartment_shell_component_list(slot.apartment_shell_components)
		slot.apartment_shell_components = build_apartment_shell_components(surviving_old_parents, slot.footprint_turfs)
		if(isnull(slot.apartment_shell_components))
			slot.quarantined = TRUE
			slot.quarantine_reason = APARTMENT_UNLOAD_FAILURE_PROTECTION
			log_runtime("District unit ([slot.block_instance?.district_id] Unit [slot.unit_number]) could not recapture an old shell parent that survived protected handoff retirement.")
		return FALSE
	return TRUE
/datum/controller/subsystem/apartments/proc/get_district_slot_sky_type(datum/district_slot/slot)
	var/datum/district_definition/definition = SSdistricts.district_definitions[slot?.block_instance?.district_id]
	return definition?.sky_turf_type || slot?.block_instance?.reservation?.turf_type || /turf/open/district_sky

/// A slot whose failed template attempt cannot be cleared as one exact guarded transaction remains server-blocked.
/// Permanent block doors/mailboxes/fans are authenticated by identity and parent; everything else reaches qdel only
/// through this barrier's turf.empty() callbacks.
/datum/controller/subsystem/apartments/proc/quarantine_failed_apartment_slot(
	datum/district_slot/slot,
	list/footprint,
	reason,
	list/cleanup_roots,
)
	if(!slot)
		return FALSE
	slot.quarantined = TRUE
	slot.quarantine_reason = APARTMENT_UNLOAD_FAILURE_PHYSICAL
	var/turf/ejection_turf = resolve_apartment_exterior_turf(slot) || find_safe_turf(extended_safety_checks = TRUE, dense_atoms = FALSE)
	var/datum/apartment_failed_load_cleanup_barrier/barrier = new(
		footprint,
		cleanup_roots,
		TRUE,
		ejection_turf,
	)
	var/barrier_ready = apartment_same_turf_footprint(footprint, slot.footprint_turfs) \
		&& barrier.matches_footprint(footprint) \
		&& barrier.cleanup_roots_are_contained(footprint) \
		&& barrier.cleanup_roots_are_guard_clearable() \
		&& evacuate_apartment_for_unload(slot) \
		&& barrier.cleanup_roots_are_contained(footprint) \
		&& barrier.seal_after_evacuation(footprint) \
		&& barrier.footprint_is_ready(footprint)
	if(!barrier_ready)
		barrier.violation_reason ||= "failed_slot_cleanup_preflight"
		retain_unresolved_living_arrival_barrier(barrier, footprint, reason)
		log_runtime("District unit ([slot.block_instance?.district_id] Unit [slot.unit_number]) quarantine could not establish an exact sealed cleanup barrier; the loaded protected footprint and root evidence were retained.")
		return FALSE
	var/sky_type = get_district_slot_sky_type(slot)
	if(!ispath(sky_type, /turf))
		barrier.violation_reason ||= "failed_slot_cleanup_sky_type"
		retain_unresolved_living_arrival_barrier(barrier, footprint, reason)
		return FALSE
	condo_atmos_prepass(footprint)
	condo_clear_turf_self_registrations(footprint)
	for(var/turf/current as anything in footprint)
		if(!current || !barrier.is_continuation_intact(TRUE) \
			|| length(current.get_all_contents_type(/mob/living)))
			barrier.violation_reason ||= "failed_slot_cleanup_coordinate_precondition"
			retain_unresolved_living_arrival_barrier(barrier, footprint, reason)
			return FALSE
		var/x = current.x
		var/y = current.y
		var/z = current.z
		var/list/retired_shell_parents = get_apartment_shell_objects_at_turf(slot, current)
		retire_apartment_shell_components_at_turf(slot, current)
		var/clear_succeeded = !!current.empty(
			sky_type,
			list(sky_type),
			flags = CHANGETURF_INHERIT_AIR | CHANGETURF_INHERIT_MOUNTS | CHANGETURF_IGNORE_APARTMENT_SHELL,
			clear_guard = barrier,
		)
		var/turf/replaced = locate(x, y, z)
		var/coordinate_cleared = clear_succeeded && replaced && replaced.type == sky_type \
			&& reservation_baseturfs_equal(replaced.baseturfs, list(sky_type)) \
			&& replaced.turf_flags == RESERVATION_TURF && replaced.blocks_air == TRUE \
			&& reservation_turf_type_physics_is_canonical(replaced, sky_type) \
			&& barrier.coordinate_has_only_expected_survivors(replaced) \
			&& barrier.is_intact(footprint, TRUE)
		if(!coordinate_cleared)
			if(!recapture_apartment_shell_objects_at_turf(slot, replaced || current, retired_shell_parents))
				slot.quarantine_reason = APARTMENT_UNLOAD_FAILURE_PROTECTION
			barrier.violation_reason ||= "failed_slot_cleanup_coordinate_postcondition"
			retain_unresolved_living_arrival_barrier(barrier, footprint, reason)
			log_runtime("District unit ([slot.block_instance?.district_id] Unit [slot.unit_number]) quarantine cleanup could not authenticate a cleared coordinate; its barrier and remaining protection were retained.")
			return FALSE
	if(!barrier.cleanup_roots_are_deleted() || !barrier.preserved_state_is_exact() \
		|| !barrier.is_intact(footprint, TRUE))
		barrier.violation_reason ||= "failed_slot_cleanup_final_physical_state"
		retain_unresolved_living_arrival_barrier(barrier, footprint, reason)
		return FALSE
	// Retire the physical authority while the exact footprint is still addressable. No movable deletion follows;
	// therefore a refusal can retain both the barrier and complete slot metadata for administrator recovery.
	if(barrier.retire_after_success(footprint) != TRUE)
		barrier.violation_reason ||= "failed_slot_cleanup_retirement"
		retain_unresolved_living_arrival_barrier(barrier, footprint, reason)
		return FALSE
	qdel(barrier)
	if(!QDELETED(barrier))
		retain_unresolved_living_arrival_barrier(barrier, footprint, reason)
		return FALSE
	clear_apartment_save_state(slot)
	unregister_slot_cap_signals(slot)
	detach_apartment_layout(slot)
	detach_apartment_shell_objects(slot)
	slot.is_loaded = FALSE
	slot.loaded_template = null
	slot.bottom_left = null
	slot.footprint_turfs = null
	log_runtime("District unit ([slot.block_instance?.district_id] Unit [slot.unit_number]) quarantined after apartment shell handoff failure: [reason].")
	return TRUE

/// Owns every post-mutation district-slot load failure. A separate EXCLUSIVE cleanup guard clears the exact
/// footprint while the same LIVING_ONLY window continues blocking arrivals; only verified cleanup releases it.
/datum/controller/subsystem/apartments/proc/contain_failed_district_slot_load(
	datum/district_slot/slot,
	list/turf/footprint,
	datum/apartment_protected_template_load/result,
	datum/apartment_living_arrival_barrier/living_only/load_window,
	reason,
)
	if(!slot || !length(footprint) || !result || !load_window)
		return FALSE
	if(result.phase == APARTMENT_PROTECTED_LOAD_LOADED_NOT_INSTALLED)
		discard_uninstalled_protected_template_load(result)
	var/cleanup_succeeded = quarantine_failed_apartment_slot(slot, footprint, reason, result.created_atoms)
	resolve_failed_apartment_load_window(load_window, footprint, cleanup_succeeded, reason)
	return cleanup_succeeded

/datum/controller/subsystem/apartments/proc/install_vacant_shell_for_unload(
	datum/district_slot/slot,
	datum/apartment_physical_unload_plan/plan,
	datum/apartment_living_arrival_barrier/living_only/load_window,
)
	if(!slot || plan?.container_ref?.resolve() != slot \
		|| !apartment_same_turf_footprint(plan.footprint_turfs, plan.vacant_footprint) \
		|| load_window?.load_window_is_safe(plan.vacant_footprint) != TRUE)
		return FALSE
	var/turf/current_bottom_left = get_apartment_bottom_left(slot)
	var/area/misc/condo/current_area = current_bottom_left ? get_area(current_bottom_left) : null
	if(istype(current_area))
		current_area.eject_blacklisted_items(resolve_apartment_exterior_turf(slot) || find_safe_turf())
	log_game("District unit ([slot.block_instance?.district_id] Unit [slot.unit_number]) unloading to protected vacant shell - was showing '[slot.loaded_template?.name]'.")
	var/list/old_shell_components = slot.apartment_shell_components
	var/datum/apartment_protected_template_load/vacant_load = new
	if(load_protected_slot_template(slot, plan.vacant_template, plan.vacant_bottom_left, plan.vacant_footprint, vacant_load, load_window) \
		&& install_loaded_slot_template_layout(slot, plan.vacant_template, vacant_load, old_shell_components) \
		&& load_window.load_window_is_safe(plan.vacant_footprint) == TRUE)
		qdel(vacant_load)
		return TRUE
	if(vacant_load.phase == APARTMENT_PROTECTED_LOAD_LOADED_NOT_INSTALLED)
		discard_uninstalled_protected_template_load(vacant_load)
	else
		vacant_load.created_atoms = cleanup_failed_protected_template_load(null, vacant_load.created_atoms)
	quarantine_failed_apartment_slot(
		slot,
		plan.footprint_turfs,
		"vacant replacement failed; retained without an unguarded rollback overlay",
		vacant_load.created_atoms,
	)
	qdel(vacant_load)
	return FALSE

/datum/controller/subsystem/apartments/proc/apply_apartment_physical_unload(
	datum/apartment_physical_unload_plan/plan,
	datum/apartment_living_arrival_barrier/living_arrival_barrier,
)
	var/datum/container = plan?.container_ref?.resolve()
	if(!container || QDELETED(container))
		return FALSE
	switch(plan.mode)
		if("district_external_clear")
			if(living_arrival_barrier?.footprint_is_ready(plan.footprint_turfs) != TRUE)
				return FALSE
			// The district coordinator owns the already-preflighted all-block physical commit.
			return TRUE
		if("legacy_release")
			if(living_arrival_barrier?.footprint_is_ready(plan.footprint_turfs) != TRUE)
				return FALSE
			var/datum/turf_reservation/condo/reservation = container
			var/turf/bottom_left = get_apartment_bottom_left(reservation)
			var/area/misc/condo/current_area = bottom_left ? get_area(bottom_left) : null
			if(istype(current_area))
				current_area.eject_blacklisted_items(resolve_apartment_exterior_turf(reservation) || find_safe_turf())
			return replace_legacy_footprint_for_unload(reservation, plan.footprint_turfs, living_arrival_barrier)
		if("district_vacant_shell")
			var/datum/apartment_living_arrival_barrier/living_only/load_window = living_arrival_barrier
			if(load_window?.load_window_is_safe(plan.footprint_turfs) != TRUE)
				return FALSE
			return install_vacant_shell_for_unload(container, plan, load_window)
	return FALSE

/// Commits only bookkeeping after the physical postconditions and protection handoff have succeeded.
/datum/controller/subsystem/apartments/proc/commit_apartment_unloaded_metadata(datum/container, district_clear_only = FALSE)
	if(!container || QDELETED(container))
		return FALSE
	var/datum/apartment_save_state/state = get_apartment_save_state(container)
	var/key = state?.owner_key
	if(!istype(container, /datum/district_slot))
		var/datum/turf_reservation/condo/reservation = container
		if(QDELETED(reservation))
			return FALSE
		if(QDELETED(state) || !key || state.container_ref?.resolve() != reservation \
			|| active_owned_apartments[key] != reservation)
			reservation.quarantined = TRUE
			reservation.quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_METADATA
			return FALSE
		// Release while the exact save-state and owner registry still authenticate this physical claim. A guarded
		// refusal keeps both publications intact so the retained barrier/claim remains discoverable for recovery.
		if(reservation.Release(TRUE) != TRUE)
			reservation.quarantined = TRUE
			reservation.quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_PHYSICAL
			return FALSE
		if(QDELETED(reservation))
			return FALSE
		if(reservation.quarantined || reservation.server_release_clear_guard \
			|| QDELETED(state) || get_apartment_save_state(reservation) != state \
			|| state.container_ref?.resolve() != reservation || state.owner_key != key \
			|| active_owned_apartments[key] != reservation || length(reservation.reserved_turfs) \
			|| length(reservation.cordon_turfs) || reservation.release_in_progress)
			reservation.quarantined = TRUE
			reservation.quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_METADATA
			return FALSE
		clear_apartment_save_state(reservation)
		if(get_apartment_save_state(reservation) || active_owned_apartments[key] != reservation)
			reservation.quarantined = TRUE
			reservation.quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_METADATA
			return FALSE
		active_owned_apartments -= key
		// The empty datum is still the terminal escrow's pinned identity. Its transaction retires it only after
		// committed-original cleanup and exact escrow finalization have stopped consuming that weakref.
		return TRUE

	var/datum/district_slot/slot = container
	if(district_clear_only)
		slot.mailbox = null
	clear_apartment_save_state(slot)
	if(key)
		active_owned_apartments -= key
	slot.is_loaded = FALSE
	if(district_clear_only)
		slot.loaded_template = null
		slot.bottom_left = null
		slot.footprint_turfs = null
	return TRUE

/// First physical phase: use the same preplanned, rollback-verified recursive evacuation transaction as whole-block
/// reservation teardown. Failure leaves the apartment loaded and protected.
/datum/controller/subsystem/apartments/proc/evacuate_apartment_for_unload(datum/container, list/content_escrows)
	if(!container || QDELETED(container))
		return FALSE
	var/list/current_bounds = resolve_apartment_bounds(container)
	var/list/footprint_turfs = current_bounds?[APARTMENT_BOUNDS_TURFS]
	if(!length(footprint_turfs))
		return FALSE
	var/turf/exterior = resolve_apartment_exterior_turf(container)
	return evacuate_reservation_occupants(
		footprint_turfs,
		exterior,
		"Space shifts around you as your apartment is safely unloaded.",
		content_escrows,
	)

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
		if(existing.quarantined || !validate_loaded_legacy_reservation_authority(ckey, slot_index, existing))
			existing.quarantined = TRUE
			existing.quarantine_reason = APARTMENT_UNLOAD_FAILURE_AUTHORITY
			return null
		return get_apartment_landing_turf(existing)

	// our_template.load() below yields, so a second concurrent call for the same owner waits here instead of
	// reloading the same footprint a second time.
	if(reservations_loading[key])
		UNTIL(!reservations_loading[key])
		existing = active_owned_apartments[key]
		if(!existing || existing.quarantined || !validate_loaded_legacy_reservation_authority(ckey, slot_index, existing))
			if(existing)
				existing.quarantined = TRUE
				existing.quarantine_reason = APARTMENT_UNLOAD_FAILURE_AUTHORITY
			return null
		return get_apartment_landing_turf(existing)
	reservations_loading[key] = TRUE
	var/turf/landing_turf = load_legacy_reservation_under_transition(ckey, slot_index, key)
	reservations_loading -= key
	return landing_turf

/// Cached floating reservations are publications, not an authority source. Reauthenticate the complete current
/// private document, exact active container/save-state tuple, template, structural policy, and shell before every
/// landing return (including a waiter draining behind a yielding first load).
/datum/controller/subsystem/apartments/proc/validate_loaded_legacy_reservation_authority(
	ckey_value,
	slot_index,
	datum/turf_reservation/condo/reservation,
)
	if(!reservation || QDELETED(reservation) || reservation.quarantined || !reservation.condo_template)
		return FALSE
	var/list/record = get_apartment_record(ckey_value, slot_index)
	if(!record || !record["content_available"] || SScondos.condo_templates[record["template_key"]] != reservation.condo_template)
		return FALSE
	var/datum/apartment_load_authority_token/token = capture_apartment_load_authority_token(record, reservation, TRUE)
	var/list/footprint = get_apartment_turfs(reservation)
	var/datum/apartment_layout_policy/layout = get_apartment_layout(reservation)
	var/datum/apartment_save_state/state = get_apartment_save_state(reservation)
	var/valid = token \
		&& revalidate_apartment_load_authority_token(token) \
		&& apartment_save_state_authority_matches(state) \
		&& length(footprint) \
		&& layout?.validate_structural_floors() \
		&& validate_apartment_shell_objects(reservation, footprint)
	qdel(token)
	return valid

/// Runs while reservations_loading[key] is held. The caller is the single release tail; this proc owns every
/// staged reservation/result until the immutable authority tuple is revalidated and publication succeeds.
/datum/controller/subsystem/apartments/proc/load_legacy_reservation_under_transition(ckey_value, slot_index, key)
	var/list/record = get_apartment_record(ckey_value, slot_index)
	if(!record || !record["content_available"])
		return null

	var/datum/map_template/condo/our_template = SScondos.condo_templates[record["template_key"]]
	if(!our_template)
		log_game("Apartment ([key]) references missing template '[record["template_key"]]'.")
		return null
	var/datum/apartment_load_authority_token/authority_token = capture_apartment_load_authority_token(record, null)
	if(!authority_token)
		return null

	if(length(active_owned_apartments) >= CONFIG_GET(number/max_concurrent_apartment_reservations))
		qdel(authority_token)
		return null

	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(
		our_template.width,
		our_template.height,
		1,
		reservation_type = /datum/turf_reservation/condo,
	)
	if(!reservation)
		qdel(authority_token)
		return null

	var/turf/bottom_left = reservation.bottom_left_turfs[1]
	if(!bottom_left)
		release_staged_legacy_reservation(reservation, "missing_bottom_left")
		qdel(authority_token)
		return null

	var/list/incoming_footprint = reservation.reserved_turfs.Copy()
	var/datum/apartment_protected_template_load/legacy_load = new
	var/datum/apartment_living_arrival_barrier/living_only/load_window = new(incoming_footprint)
	if(load_window.load_window_is_safe(incoming_footprint) != TRUE)
		contain_failed_legacy_apartment_load(
			reservation,
			legacy_load,
			null,
			load_window,
			incoming_footprint,
			"initial living-arrival load window refused",
		)
		qdel(legacy_load)
		qdel(authority_token)
		return null
	var/datum/apartment_shell_capture_window/capture_window = begin_apartment_shell_capture_window(incoming_footprint)
	if(!capture_window)
		contain_failed_legacy_apartment_load(
			reservation,
			legacy_load,
			null,
			load_window,
			incoming_footprint,
			"capture window refused",
		)
		qdel(legacy_load)
		qdel(authority_token)
		return null
	legacy_load.phase = APARTMENT_PROTECTED_LOAD_CAPTURE_OPEN
	legacy_load.created_atoms = list()
	legacy_load.mutated = TRUE
	legacy_load.bounds = load_condo_template(our_template, bottom_left, created_atoms = legacy_load.created_atoms)
	// First instruction after the yielding loader returns: direct database mutation is a post-mutation failure,
	// even though ordinary sale/deletion paths are synchronously excluded by reservations_loading. The full scan
	// comes first because raw loc assignment can bypass every movement signal.
	if(load_window.load_window_is_safe(incoming_footprint) != TRUE \
		|| !legacy_load.bounds \
		|| !revalidate_apartment_load_authority_token(authority_token))
		contain_failed_legacy_apartment_load(
			reservation,
			legacy_load,
			capture_window,
			load_window,
			incoming_footprint,
			"template load or post-yield authority validation failed",
		)
		qdel(legacy_load)
		qdel(authority_token)
		return null
	legacy_load.shell_components = capture_window.finish(legacy_load.created_atoms)
	if(isnull(legacy_load.shell_components))
		contain_failed_legacy_apartment_load(
			reservation,
			legacy_load,
			capture_window,
			load_window,
			incoming_footprint,
			"shell capture failed",
		)
		qdel(legacy_load)
		qdel(authority_token)
		return null
	legacy_load.phase = APARTMENT_PROTECTED_LOAD_LOADED_NOT_INSTALLED
	qdel(capture_window)
	if(load_window.load_window_is_safe(incoming_footprint) != TRUE)
		contain_failed_legacy_apartment_load(
			reservation,
			legacy_load,
			null,
			load_window,
			incoming_footprint,
			"post-capture living-arrival validation failed",
		)
		qdel(legacy_load)
		qdel(authority_token)
		return null
	reservation.condo_template = our_template

	if(load_window.load_window_is_safe(incoming_footprint) != TRUE \
		|| !revalidate_apartment_load_authority_token(authority_token))
		contain_failed_legacy_apartment_load(
			reservation,
			legacy_load,
			null,
			load_window,
			incoming_footprint,
			"authority changed before install",
		)
		qdel(legacy_load)
		qdel(authority_token)
		return null
	link_owned_apartment_turfs(reservation, record)
	if(!capture_apartment_layout(reservation) \
		|| load_window.load_window_is_safe(incoming_footprint) != TRUE)
		log_runtime("Apartment ([key]) template '[our_template.name]' contains an unclassified structural coordinate; load aborted.")
		contain_failed_legacy_apartment_load(
			reservation,
			legacy_load,
			null,
			load_window,
			incoming_footprint,
			"layout capture or living-arrival validation failed",
		)
		qdel(legacy_load)
		qdel(authority_token)
		return null
	reservation.apartment_shell_components = legacy_load.shell_components
	legacy_load.shell_components = null
	legacy_load.phase = APARTMENT_PROTECTED_LOAD_INSTALLED_SLOT_OWNED
	if(load_window.load_window_is_safe(incoming_footprint) != TRUE \
		|| !validate_apartment_shell_objects(reservation, incoming_footprint))
		contain_failed_legacy_apartment_load(
			reservation,
			legacy_load,
			null,
			load_window,
			incoming_footprint,
			"installed shell failed load-window validation",
		)
		qdel(legacy_load)
		qdel(authority_token)
		return null

	// On the very first load (contents_version still 0), leave the template's own furniture/turfs as loaded -
	// there's nothing in the save to reconcile against yet.
	if(record["contents_version"])
		if(!restore_apartment_content(reservation, record) \
			|| load_window.load_window_is_safe(incoming_footprint) != TRUE)
			contain_failed_legacy_apartment_load(
				reservation,
				legacy_load,
				null,
				load_window,
				incoming_footprint,
				"authenticated content restore or living-arrival validation failed",
			)
			qdel(legacy_load)
			qdel(authority_token)
			return null
	var/datum/apartment_layout_policy/reservation_layout = get_apartment_layout(reservation)
	if(!reservation_layout?.validate_structural_floors() \
		|| !validate_apartment_shell_objects(reservation, incoming_footprint) \
		|| load_window.load_window_is_safe(incoming_footprint) != TRUE)
		contain_failed_legacy_apartment_load(
			reservation,
			legacy_load,
			null,
			load_window,
			incoming_footprint,
			"restored apartment failed structural or living-arrival validation",
		)
		qdel(legacy_load)
		qdel(authority_token)
		return null

	// Spawned once, after clear/restore have run - clear_template_placed_objects() would delete this too otherwise.
	var/turf/mailbox_turf = get_apartment_mailbox_turf(reservation)
	if(mailbox_turf)
		reservation.mailbox = new /obj/structure/apartment_mailbox(mailbox_turf)
		reservation.mailbox.owner_ckey = record["owner_ckey"]
		reservation.mailbox.owner_slot_index = record["owner_slot_index"]
	if(load_window.load_window_is_safe(incoming_footprint) != TRUE)
		contain_failed_legacy_apartment_load(
			reservation,
			legacy_load,
			null,
			load_window,
			incoming_footprint,
			"mailbox initialization failed living-arrival validation",
		)
		qdel(legacy_load)
		qdel(authority_token)
		return null

	register_condo_cap_signals(reservation.reserved_turfs)
	apply_apartment_environment(reservation, record)
	if(load_window.load_window_is_safe(incoming_footprint) != TRUE \
		|| !revalidate_apartment_load_authority_token(authority_token))
		contain_failed_legacy_apartment_load(
			reservation,
			legacy_load,
			null,
			load_window,
			incoming_footprint,
			"environment application or authority validation failed",
			TRUE,
		)
		qdel(legacy_load)
		qdel(authority_token)
		return null

	if(!initialize_apartment_save_state(reservation, authority_token.owner_ckey, authority_token.owner_slot_index, authority_token) \
		|| load_window.load_window_is_safe(incoming_footprint) != TRUE \
		|| !apartment_save_state_authority_matches(get_apartment_save_state(reservation)))
		contain_failed_legacy_apartment_load(
			reservation,
			legacy_load,
			null,
			load_window,
			incoming_footprint,
			"save-state initialization or living-arrival validation failed",
			TRUE,
		)
		qdel(legacy_load)
		qdel(authority_token)
		return null
	var/turf/landing_turf = get_apartment_landing_turf(reservation)
	if(!landing_turf \
		|| load_window.load_window_is_safe(incoming_footprint) != TRUE \
		|| !revalidate_apartment_load_authority_token(authority_token) \
		|| !retire_successful_apartment_load_window(load_window, incoming_footprint, "legacy apartment publication"))
		contain_failed_legacy_apartment_load(
			reservation,
			legacy_load,
			null,
			load_window,
			incoming_footprint,
			"final legacy apartment publication validation failed",
			TRUE,
		)
		qdel(legacy_load)
		qdel(authority_token)
		return null
	// No yielding or callback-capable work may be inserted between load-window retirement and publication.
	active_owned_apartments[authority_token.owner_key] = reservation
	legacy_load.phase = APARTMENT_PROTECTED_LOAD_PUBLISHED
	qdel(legacy_load)
	qdel(authority_token)
	return landing_turf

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
/datum/controller/subsystem/apartments/proc/rotate_loaded_interior(datum/district_slot/slot, list/bounds, datum/map_template/condo/loaded_template, trusted_apartment_turf_change = FALSE)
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
			new_turf = destination_turf.ChangeTurf(
				source[1],
				flags = CHANGETURF_INHERIT_AIR | CHANGETURF_INHERIT_MOUNTS | (trusted_apartment_turf_change ? CHANGETURF_IGNORE_APARTMENT_SHELL : NONE),
			)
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
/datum/controller/subsystem/apartments/proc/is_district_slot_entry_blocked(datum/district_slot/slot)
	if(!slot || slot.unload_in_progress || slot.quarantined)
		return TRUE
	var/datum/district/district = SSdistricts.districts[slot.block_instance?.district_id]
	return !!district && (district.is_unloading || district.quarantined || district.claim_in_progress)

/datum/controller/subsystem/apartments/proc/capture_apartment_load_authority_token(list/record, expected_container, expected_active = FALSE)
	if(!islist(record))
		return null
	var/normalized_ckey = ckey(record["owner_ckey"])
	var/slot_index = record["owner_slot_index"]
	var/key = owner_key(normalized_ckey, slot_index)
	var/datum/json_database/apartment_authority/database = authority_registries[key]
	var/list/current_authority = get_apartment_authority(normalized_ckey, slot_index)
	if(!key || !database || !current_authority || !authority_matches_district_assignment(current_authority))
		return null
	for(var/field in current_authority)
		if(current_authority[field] != record[field])
			return null
	var/active_container = active_owned_apartments[key]
	if(expected_active ? active_container != expected_container : !isnull(active_container))
		return null
	var/datum/apartment_save_state/state = expected_active ? get_apartment_save_state(expected_container) : null
	if(expected_active && (!state || state.owner_key != key || state.owner_ckey != normalized_ckey || state.owner_slot_index != slot_index))
		return null

	var/datum/apartment_load_authority_token/token = new
	token.owner_key = key
	token.owner_ckey = normalized_ckey
	token.owner_slot_index = slot_index
	token.authority_load_status = database.get_load_status()
	token.authority_snapshot = current_authority.Copy()
	token.authority_schema_version = current_authority["authority_schema_version"]
	token.generation_counter = current_authority["generation_counter"]
	token.current_generation = current_authority["current_generation"]
	token.current_sha256 = current_authority["current_sha256"]
	token.has_saved_contents = current_authority["has_saved_contents"]
	token.template_key = current_authority["template_key"]
	token.district_id = current_authority["district_id"]
	token.block_instance_id = current_authority["block_instance_id"]
	token.district_slot_index = current_authority["district_slot_index"]
	token.database_ref = WEAKREF(database)
	token.container_ref = expected_container ? WEAKREF(expected_container) : null
	token.expected_active = expected_active
	if(state)
		token.save_state_ref = WEAKREF(state)
		token.save_state_generation = state.load_generation
	return token

/datum/controller/subsystem/apartments/proc/revalidate_apartment_load_authority_token(datum/apartment_load_authority_token/token)
	var/datum/json_database/apartment_authority/database = token?.database_ref?.resolve()
	if(!token || database != authority_registries[token.owner_key] || database.get_load_status() != token.authority_load_status)
		return FALSE
	var/list/current_authority = get_apartment_authority(token.owner_ckey, token.owner_slot_index)
	if(!current_authority || !authority_matches_district_assignment(current_authority))
		return FALSE
	if(!islist(token.authority_snapshot) || !deep_compare_list(current_authority, token.authority_snapshot))
		return FALSE
	var/expected_container = token.container_ref?.resolve()
	if(token.district_id)
		var/datum/district_slot/slot = expected_container
		if(!istype(slot) \
			|| SSdistricts.get_slot_for_owner(token.owner_ckey, token.owner_slot_index) != slot \
			|| ckey(slot.owner_ckey) != token.owner_ckey \
			|| slot.owner_slot_index != token.owner_slot_index \
			|| slot.block_instance?.district_id != token.district_id \
			|| slot.block_instance?.block_instance_id != token.block_instance_id \
			|| slot.slot_index != token.district_slot_index)
			return FALSE
	else if(SSdistricts.get_slot_for_owner(token.owner_ckey, token.owner_slot_index))
		return FALSE
	var/active_container = active_owned_apartments[token.owner_key]
	if(token.expected_active)
		if(active_container != expected_container)
			return FALSE
		var/datum/apartment_save_state/state = token.save_state_ref?.resolve()
		if(!state || get_apartment_save_state(expected_container) != state \
			|| state.load_generation != token.save_state_generation \
			|| state.owner_key != token.owner_key \
			|| state.owner_ckey != token.owner_ckey \
			|| state.owner_slot_index != token.owner_slot_index)
			return FALSE
	else if(!isnull(active_container))
		return FALSE
	return TRUE

/datum/controller/subsystem/apartments/proc/validate_loaded_district_slot_authority(datum/district_slot/slot)
	if(!slot?.owner_ckey || !slot.is_loaded || !slot.bottom_left || !slot.loaded_template || !length(slot.footprint_turfs))
		return FALSE
	var/list/record = get_apartment_record(slot.owner_ckey, slot.owner_slot_index)
	if(!record || !record["content_available"] || SScondos.condo_templates[record["template_key"]] != slot.loaded_template)
		return FALSE
	var/datum/apartment_load_authority_token/token = capture_apartment_load_authority_token(record, slot, TRUE)
	var/valid = token \
		&& revalidate_apartment_load_authority_token(token) \
		&& apartment_save_state_authority_matches(get_apartment_save_state(slot))
	qdel(token)
	return valid

/// Authenticates the only coordinate set an owned district template may replace. Once a slot already owns a live
/// vacant/owned footprint, equality with that set is the whole authority. A genuinely-new slot instead derives its
/// first set from the configured room template and registered block geometry; no mutable caller-supplied bounds can
/// enlarge it or select another template.
/datum/controller/subsystem/apartments/proc/authorize_district_slot_load_footprint(
	datum/district_slot/slot,
	datum/map_template/condo/template,
	list/record,
)
	if(!slot || !template || !islist(record))
		return null
	var/datum/district_block_instance/instance = slot.block_instance
	var/district_id = instance?.district_id
	var/datum/district/district = SSdistricts.districts[district_id]
	var/datum/district_definition/definition = SSdistricts.district_definitions[district_id]
	if(!instance || !district || !definition || !district.is_loaded || !instance.is_loaded)
		return null
	if(SSdistricts.block_instances[instance.block_instance_id] != instance \
		|| !(instance.block_instance_id in district.block_instance_ids) \
		|| instance.slots?["[slot.slot_index]"] != slot)
		return null
	if(!slot.front_door || QDELETED(slot.front_door) || slot.front_door.resolved_slot != slot)
		return null
	if(ckey(slot.owner_ckey) != record["owner_ckey"] \
		|| slot.owner_slot_index != record["owner_slot_index"] \
		|| SSdistricts.get_slot_for_owner(record["owner_ckey"], record["owner_slot_index"]) != slot)
		return null
	if(record["district_id"] != district_id \
		|| record["block_instance_id"] != instance.block_instance_id \
		|| record["district_slot_index"] != slot.slot_index)
		return null
	if(definition.interior_templates_by_room_type?[slot.room_type] != template)
		return null

	var/turf/expected_bottom_left = solve_interior_bottom_left(slot, template)
	var/list/expected_footprint = predicted_footprint_at(expected_bottom_left, template)
	if(!expected_bottom_left || template.width < 1 || template.height < 1 \
		|| length(expected_footprint) != template.width * template.height)
		return null
	var/datum/apartment_slot_load_footprint_authority/authority = new
	authority.bottom_left = expected_bottom_left
	authority.footprint_turfs = expected_footprint.Copy()
	if(length(slot.footprint_turfs))
		if(!slot.bottom_left || !slot.loaded_template \
			|| !apartment_same_turf_footprint(expected_footprint, slot.footprint_turfs))
			qdel(authority)
			return null
		return authority

	// Null is the one legitimate first-load state. Any mixture of pre-existing slot metadata or protection is an
	// unauthenticated partial handoff, never permission to infer a replacement region.
	if(slot.bottom_left || slot.loaded_template || slot.apartment_layout || length(slot.apartment_shell_components))
		qdel(authority)
		return null
	var/list/block_footprint = SSdistricts.get_block_footprint_turfs(instance)
	if(!length(block_footprint) || !validate_apartment_shell_objects(instance, block_footprint))
		qdel(authority)
		return null
	var/list/block_lookup = list()
	for(var/turf/block_turf as anything in block_footprint)
		block_lookup[block_turf] = TRUE
	for(var/turf/expected_turf as anything in expected_footprint)
		if(!block_lookup[expected_turf])
			qdel(authority)
			return null
	if(!block_lookup[get_turf(slot.front_door)])
		qdel(authority)
		return null
	authority.initial_handoff = TRUE
	authority.block_instance_ref = WEAKREF(instance)
	authority.original_block_shell_components = islist(instance.apartment_shell_components) \
		? instance.apartment_shell_components.Copy() \
		: list()
	return authority

/// Carves only non-permanent shell parents inside the authenticated first footprint out of block ownership. The
/// permanent district doors/mailbox remain block-protected; the embedded vacant shell becomes slot-protected so the
/// ordinary protected template handoff can retire it after the replacement validates.
/datum/controller/subsystem/apartments/proc/establish_initial_district_slot_handoff(
	datum/district_slot/slot,
	datum/map_template/condo/template,
	datum/apartment_slot_load_footprint_authority/authority,
)
	if(!authority?.initial_handoff || authority.block_instance_ref?.resolve() != slot?.block_instance)
		return FALSE
	var/datum/district_block_instance/instance = slot.block_instance
	var/list/footprint_lookup = list()
	for(var/turf/current as anything in authority.footprint_turfs)
		footprint_lookup[current] = TRUE
	var/list/transferred_components = list()
	var/list/retained_components = list()
	for(var/datum/component/apartment_shell_protection/protection as anything in authority.original_block_shell_components)
		var/obj/protected_parent = protection?.parent
		if(protected_parent && footprint_lookup[get_turf(protected_parent)] && !is_district_block_architecture(protected_parent))
			transferred_components += protection
		else
			retained_components += protection

	instance.apartment_shell_components = retained_components
	slot.apartment_shell_components = transferred_components
	slot.bottom_left = authority.bottom_left
	slot.loaded_template = template
	slot.footprint_turfs = authority.footprint_turfs.Copy()
	if(!capture_apartment_layout(slot) \
		|| !validate_apartment_shell_objects(slot, slot.footprint_turfs) \
		|| !validate_apartment_shell_objects(instance, SSdistricts.get_block_footprint_turfs(instance)))
		rollback_initial_district_slot_handoff(slot, authority)
		return FALSE
	return TRUE

/// Valid only before load_protected_slot_template() reports physical mutation.
/datum/controller/subsystem/apartments/proc/rollback_initial_district_slot_handoff(
	datum/district_slot/slot,
	datum/apartment_slot_load_footprint_authority/authority,
)
	if(!authority?.initial_handoff || authority.block_instance_ref?.resolve() != slot?.block_instance)
		return FALSE
	detach_apartment_layout(slot)
	slot.block_instance.apartment_shell_components = authority.original_block_shell_components.Copy()
	slot.apartment_shell_components = null
	slot.bottom_left = null
	slot.loaded_template = null
	slot.footprint_turfs = null
	return validate_apartment_shell_objects(slot.block_instance, SSdistricts.get_block_footprint_turfs(slot.block_instance))

/datum/controller/subsystem/apartments/proc/ensure_slot_loaded(datum/district_slot/slot)
	if(is_district_slot_entry_blocked(slot))
		return null
	// A second trigger landing while a first load is mid-flight is a real race - our_template.load() yields, and
	// the base airlock's own re-entrancy guard doesn't cover this proc.
	if(slot.is_loading)
		UNTIL(!slot.is_loading)
	if(is_district_slot_entry_blocked(slot))
		return null
	if(slot.is_loaded)
		if(validate_loaded_district_slot_authority(slot))
			return get_apartment_landing_turf(slot)
		quarantine_apartment_container(slot, APARTMENT_UNLOAD_FAILURE_AUTHORITY)
		return null
	if(!slot.owner_ckey)
		return null
	slot.is_loading = TRUE
	var/turf/landing_turf = load_district_slot_under_transition(slot)
	slot.is_loading = FALSE
	return landing_turf

/// Runs under slot.is_loading. Keeping that lock release in ensure_slot_loaded() gives every success/failure a
/// single tail even though the yielding template handoff has multiple phase-specific cleanup branches.
/datum/controller/subsystem/apartments/proc/load_district_slot_under_transition(datum/district_slot/slot)
	// Capture the requester's complete authority and exact slot assignment before district loading can yield. A
	// sale/reassignment that bypasses the public transition gate while the district is rebuilding must not let this
	// stale request continue under the replacement owner's now-current mutable slot fields.
	var/list/record = get_apartment_record(slot.owner_ckey, slot.owner_slot_index)
	if(!record || !record["content_available"])
		return null
	var/datum/apartment_load_authority_token/authority_token = capture_apartment_load_authority_token(record, slot)
	if(!authority_token)
		return null

	// A district slot's own door(s) only physically exist once its district is loaded.
	if(!SSdistricts.ensure_district_loaded(slot.block_instance.district_id) \
		|| !revalidate_apartment_load_authority_token(authority_token))
		qdel(authority_token)
		return null
	if(is_district_slot_entry_blocked(slot))
		qdel(authority_token)
		return null

	var/datum/map_template/condo/our_template = SScondos.condo_templates[record["template_key"]]
	if(!our_template)
		log_game("District unit ([slot.block_instance.district_id] Unit [slot.unit_number]) references missing template '[record["template_key"]]'.")
		qdel(authority_token)
		return null
	log_game("District unit ([slot.block_instance.district_id] Unit [slot.unit_number]) loading owned template '[our_template.name]' (record template_key '[record["template_key"]]', contents_version [record["contents_version"]]).")

	// /turf/proc/empty() force-qdel()s anything standing on a turf except dead observers/landmarks/docking ports -
	// evacuate before loading, or a living mob wandering onto this footprint would be permanently deleted.
	var/datum/apartment_slot_load_footprint_authority/footprint_authority = authorize_district_slot_load_footprint(slot, our_template, record)
	if(!footprint_authority)
		log_runtime("District unit ([slot.block_instance.district_id] Unit [slot.unit_number]) owned template footprint is not authorized by its configured room and live protected block geometry; load refused before mutation.")
		qdel(authority_token)
		return null
	var/turf/bottom_left_turf = footprint_authority.bottom_left
	var/list/incoming_footprint = footprint_authority.footprint_turfs
	var/datum/apartment_living_arrival_barrier/living_only/load_window = new(
		incoming_footprint,
		resolve_apartment_exterior_turf(slot),
	)
	if(load_window.load_window_is_safe(incoming_footprint) != TRUE)
		evacuate_reservation_occupants(
			incoming_footprint,
			resolve_apartment_exterior_turf(slot),
			extra_barriers = list(load_window),
		)
		retain_unresolved_living_arrival_barrier(load_window, incoming_footprint, "initial district-slot load window refused")
		quarantine_apartment_container(slot, APARTMENT_UNLOAD_FAILURE_PROTECTION)
		qdel(footprint_authority)
		qdel(authority_token)
		return null
	if(footprint_authority.initial_handoff && !establish_initial_district_slot_handoff(slot, our_template, footprint_authority))
		log_runtime("District unit ([slot.block_instance.district_id] Unit [slot.unit_number]) could not transfer its authenticated embedded vacant shell into slot ownership; load refused before template mutation.")
		if(!retire_successful_apartment_load_window(load_window, incoming_footprint, "aborted initial district-slot shell handoff"))
			quarantine_apartment_container(slot, APARTMENT_UNLOAD_FAILURE_PROTECTION)
		qdel(footprint_authority)
		qdel(authority_token)
		return null
	var/load_window_safe_before_evacuation = load_window.load_window_is_safe(incoming_footprint) == TRUE
	var/occupants_evacuated = evacuate_reservation_occupants(
		incoming_footprint,
		resolve_apartment_exterior_turf(slot),
		extra_barriers = list(load_window),
	)
	var/load_window_safe_after_evacuation = load_window.load_window_is_safe(incoming_footprint) == TRUE
	if(!load_window_safe_before_evacuation || !occupants_evacuated || !load_window_safe_after_evacuation)
		var/rollback_succeeded = !footprint_authority.initial_handoff \
			|| rollback_initial_district_slot_handoff(slot, footprint_authority)
		if(!rollback_succeeded \
			|| !retire_successful_apartment_load_window(load_window, incoming_footprint, "aborted district-slot evacuation"))
			retain_unresolved_living_arrival_barrier(load_window, incoming_footprint, "aborted district-slot evacuation")
			quarantine_apartment_container(slot, APARTMENT_UNLOAD_FAILURE_PROTECTION)
		qdel(footprint_authority)
		qdel(authority_token)
		return null

	// Keep the vacant shell/layout protection live across the yielding template load. New shell dependencies receive
	// capture-window protection during Initialize(), and only the synchronous rotation is temporarily rebased.
	var/list/old_shell_components = slot.apartment_shell_components
	var/datum/apartment_protected_template_load/owned_load = new
	// Removing the outgoing turf type's self-listeners is already physical mutation; every failure from here takes
	// the guarded quarantine path instead of attempting the pre-mutation ownership rollback.
	owned_load.mutated = TRUE
	condo_clear_turf_self_registrations(incoming_footprint)
	if(!load_protected_slot_template(slot, our_template, bottom_left_turf, incoming_footprint, owned_load, load_window))
		contain_failed_district_slot_load(
			slot,
			incoming_footprint,
			owned_load,
			load_window,
			"owned template load could not establish a protected shell",
		)
		qdel(owned_load)
		qdel(authority_token)
		qdel(footprint_authority)
		return null
	// This is the first instruction after the yielding template load. A direct authority mutation that bypassed the
	// transition gate is post-mutation and must destroy the staged result while retaining the slot quarantine gate.
	if(load_window.load_window_is_safe(incoming_footprint) != TRUE \
		|| !revalidate_apartment_load_authority_token(authority_token))
		contain_failed_district_slot_load(
			slot,
			incoming_footprint,
			owned_load,
			load_window,
			"owner authority or living-arrival state changed during protected template load",
		)
		qdel(owned_load)
		qdel(authority_token)
		qdel(footprint_authority)
		return null
	if(!install_loaded_slot_template_layout(slot, our_template, owned_load, old_shell_components) \
		|| load_window.load_window_is_safe(incoming_footprint) != TRUE)
		contain_failed_district_slot_load(
			slot,
			incoming_footprint,
			owned_load,
			load_window,
			"owned template load could not establish a protected shell",
		)
		qdel(owned_load)
		qdel(authority_token)
		qdel(footprint_authority)
		return null
	if(load_window.load_window_is_safe(incoming_footprint) != TRUE \
		|| !revalidate_apartment_load_authority_token(authority_token))
		contain_failed_district_slot_load(
			slot,
			incoming_footprint,
			owned_load,
			load_window,
			"owner authority changed before owned layout linkage",
		)
		qdel(owned_load)
		qdel(authority_token)
		qdel(footprint_authority)
		return null

	link_owned_apartment_turfs(slot, record)
	if(load_window.load_window_is_safe(incoming_footprint) != TRUE)
		contain_failed_district_slot_load(
			slot,
			incoming_footprint,
			owned_load,
			load_window,
			"owned layout linkage failed living-arrival validation",
		)
		qdel(owned_load)
		qdel(authority_token)
		qdel(footprint_authority)
		return null

	if(record["contents_version"])
		if(!restore_apartment_content(slot, record) \
			|| load_window.load_window_is_safe(incoming_footprint) != TRUE)
			contain_failed_district_slot_load(
				slot,
				incoming_footprint,
				owned_load,
				load_window,
				"authenticated content restore or living-arrival validation failed after owned shell replacement",
			)
			qdel(owned_load)
			qdel(authority_token)
			qdel(footprint_authority)
			return null

	var/datum/apartment_layout_policy/slot_layout = get_apartment_layout(slot)
	if(!slot_layout?.validate_structural_floors() \
		|| !validate_apartment_shell_objects(slot, incoming_footprint) \
		|| load_window.load_window_is_safe(incoming_footprint) != TRUE)
		contain_failed_district_slot_load(
			slot,
			incoming_footprint,
			owned_load,
			load_window,
			"owned layout failed post-restore structural or living-arrival validation",
		)
		qdel(owned_load)
		qdel(authority_token)
		qdel(footprint_authority)
		return null
	condo_repair_missing_lighting(slot.footprint_turfs, "unit [slot.block_instance.district_id] #[slot.unit_number]")
	apply_apartment_environment(slot, record)
	if(load_window.load_window_is_safe(incoming_footprint) != TRUE)
		contain_failed_district_slot_load(
			slot,
			incoming_footprint,
			owned_load,
			load_window,
			"lighting or environment application failed living-arrival validation",
		)
		qdel(owned_load)
		qdel(authority_token)
		qdel(footprint_authority)
		return null

	var/turf/landing_turf = get_apartment_landing_turf(slot)
	if(!landing_turf \
		|| load_window.load_window_is_safe(incoming_footprint) != TRUE \
		|| !revalidate_apartment_load_authority_token(authority_token))
		contain_failed_district_slot_load(
			slot,
			incoming_footprint,
			owned_load,
			load_window,
			"owner authority changed before active apartment publication",
		)
		qdel(owned_load)
		qdel(authority_token)
		qdel(footprint_authority)
		return null
	// No mailbox spawn here, unlike the floating-reservation path above - a district slot's mailbox is permanent
	// block architecture, wired once at registration time. The cap hooks are not: they only do anything inside a
	// loaded, owned unit, so they follow ownership rather than the block.
	register_slot_cap_signals(slot)

	if(!initialize_apartment_save_state(slot, authority_token.owner_ckey, authority_token.owner_slot_index, authority_token) \
		|| load_window.load_window_is_safe(incoming_footprint) != TRUE \
		|| !apartment_save_state_authority_matches(get_apartment_save_state(slot)))
		contain_failed_district_slot_load(
			slot,
			incoming_footprint,
			owned_load,
			load_window,
			"owned publication could not bind its exact authority token or living-arrival state",
		)
		qdel(owned_load)
		qdel(authority_token)
		qdel(footprint_authority)
		return null
	if(load_window.load_window_is_safe(incoming_footprint) != TRUE \
		|| !revalidate_apartment_load_authority_token(authority_token) \
		|| !retire_successful_apartment_load_window(load_window, incoming_footprint, "district-slot apartment publication"))
		contain_failed_district_slot_load(
			slot,
			incoming_footprint,
			owned_load,
			load_window,
			"final district-slot apartment publication validation failed",
		)
		qdel(owned_load)
		qdel(authority_token)
		qdel(footprint_authority)
		return null
	// No yielding or callback-capable work may be inserted between load-window retirement and publication.
	slot.is_loaded = TRUE
	active_owned_apartments[authority_token.owner_key] = slot
	owned_load.phase = APARTMENT_PROTECTED_LOAD_PUBLISHED
	qdel(owned_load)
	qdel(authority_token)
	qdel(footprint_authority)
	return landing_turf

/// Saves (if loaded and owned) and clears a district slot's own physical/loadedness state, for a whole-district
/// unload - never called for the routine "owner just walked out" case. Deliberately does not load the vacant
/// shell - the caller is about to force-clear every turf's contents across the whole block regardless.
/datum/controller/subsystem/apartments/proc/save_and_clear_slot_for_district_unload(datum/district_slot/slot)
	if(!slot?.is_loaded)
		return TRUE
	if(!slot.owner_ckey)
		// Vacant physical shells are cleared only by the all-block coordinator, which owns their block protection.
		return FALSE
	var/datum/apartment_save_state/state = get_apartment_save_state(slot)
	var/datum/apartment_unload_transaction/transaction = new(src, slot.owner_ckey, slot.owner_slot_index, "district_slot_unload", slot, state?.load_generation)
	var/success = transaction.execute(TRUE)
	qdel(transaction)
	return success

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

/// Retires the exact eligible template roots without deconstructing their mounts. Unexpected residue rejects the
/// restore rather than joining its saved graph; protected/excluded roots and all turfs remain outside the clear.
/datum/controller/subsystem/apartments/proc/clear_template_placed_objects(container)
	var/list/bounds = resolve_apartment_bounds(container)
	if(!bounds)
		return FALSE
	var/list/to_clear = list()
	var/list/preserved = list()
	for(var/turf/current_turf as anything in bounds[APARTMENT_BOUNDS_TURFS])
		for(var/obj/placed as anything in current_turf.contents)
			if(is_apartment_shell_protected(placed) || !condo_safe_to_persist(placed))
				preserved[REF(placed)] = list("object" = placed, "turf" = get_turf(placed))
				continue
			to_clear |= placed
	for(var/reference in preserved)
		var/list/record = preserved[reference]
		var/obj/placed = record["object"]
		var/datum/component/atom_mounted/mount = placed.GetComponent(/datum/component/atom_mounted)
		if(mount && (mount.hanging_support_atom in to_clear))
			return FALSE
	// Detach only objects being retired, before deleting any of their supports across the whole footprint.
	for(var/obj/placed as anything in to_clear)
		qdel(placed.GetComponent(/datum/component/atom_mounted))
	for(var/obj/placed as anything in to_clear)
		if(!QDELETED(placed))
			qdel(placed)
	for(var/reference in preserved)
		var/list/record = preserved[reference]
		var/obj/placed = record["object"]
		if(QDELETED(placed) || placed.loc != record["turf"])
			return FALSE
	for(var/turf/current_turf as anything in bounds[APARTMENT_BOUNDS_TURFS])
		for(var/obj/remaining as anything in current_turf.contents)
			if(!QDELETED(remaining) && !preserved[REF(remaining)])
				return FALSE
	log_game("Apartment reservation at [bounds[APARTMENT_BOUNDS_BOTTOM_LEFT]]: cleared [length(to_clear)] template-placed object(s) before restore.")
	return TRUE

/// Fully sanitized restore plan. It contains resolved runtime references and type paths, so it never crosses the
/// authenticated JSON boundary and is discarded after this one load attempt.
/datum/apartment_restore_plan
	var/list/object_entries = list()
	var/list/turf_entries = list()
	var/datum/apartment_prepared_envelope/prepared_envelope

/datum/apartment_restore_plan/Destroy()
	QDEL_NULL(prepared_envelope)
	object_entries = null
	turf_entries = null
	return ..()

/// Resolves and validates the complete turf/object graph before the first template object is cleared, turf is
/// changed, or object is instantiated. A hostile authenticated fixture therefore has no partial-application path.
/datum/controller/subsystem/apartments/proc/build_apartment_restore_plan(container, list/record)
	var/list/bounds = resolve_apartment_bounds(container)
	var/datum/apartment_layout_policy/layout = get_apartment_layout(container)
	if(!bounds || !layout)
		return null
	var/turf/bottom_left = bounds[APARTMENT_BOUNDS_BOTTOM_LEFT]
	var/raw_objects = record["objects"]
	if(isnull(raw_objects))
		raw_objects = list()
	if(!islist(raw_objects))
		return null
	var/raw_turfs = record["turfs"]
	if(isnull(raw_turfs))
		raw_turfs = list()
	if(!islist(raw_turfs))
		return null

	var/datum/apartment_restore_plan/plan = new
	var/datum/apartment_save_state/state = get_apartment_save_state(container)
	var/expected_ckey = record["owner_ckey"] || state?.owner_ckey
	var/expected_slot = isnull(record["owner_slot_index"]) ? state?.owner_slot_index : record["owner_slot_index"]
	var/datum/json_database/apartment_authority/database = authority_registries[owner_key(expected_ckey, expected_slot)]
	var/list/basis = state?.authority_snapshot || database?.get() || list()
	plan.prepared_envelope = content_store.prepare_canonical_envelope(expected_ckey, expected_slot, basis, record)
	if(!plan.prepared_envelope.success)
		report_security_rejection(expected_ckey, expected_slot, plan.prepared_envelope.generation, "restore", plan.prepared_envelope.reason == APARTMENT_CONTENT_STORE_OVERSIZED ? "byte_cap" : "malformed", list("byte_count" = plan.prepared_envelope.byte_count))
		qdel(plan)
		return null
	// Sanitize the same detached canonical graph that passed the complete envelope bound.
	raw_objects = plan.prepared_envelope.canonical_record["objects"]
	raw_turfs = plan.prepared_envelope.canonical_record["turfs"]
	var/datum/apartment_persistence_budget/budget = new
	var/list/visited = list()
	for(var/list/raw_entry as anything in raw_objects)
		var/datum/apartment_persistence_result/result = persistence_policy.sanitize_saved_entry(raw_entry, 0, TRUE, budget, visited)
		if(result.classification != APARTMENT_PERSIST_ALLOWED)
			report_security_rejection(expected_ckey, expected_slot, plan.prepared_envelope.generation, "restore", result.reason, list())
			qdel(plan)
			return null
		var/list/entry = result.canonical_entry
		if(!isnum(entry["offset_x"]) || !isnum(entry["offset_y"]) || entry["offset_x"] < 0 || entry["offset_x"] >= bounds[APARTMENT_BOUNDS_WIDTH] || entry["offset_y"] < 0 || entry["offset_y"] >= bounds[APARTMENT_BOUNDS_HEIGHT])
			qdel(plan)
			return null
		var/turf/spawn_turf = locate(bottom_left.x + entry["offset_x"], bottom_left.y + entry["offset_y"], bottom_left.z)
		// Content placement does not replace the turf: hotel floors and wall-mounted decoration are saved too.
		// Only the turf-entry loop below requires a finishable coordinate; captured shell instances stay excluded.
		if(!spawn_turf || !layout.classification_by_turf[spawn_turf])
			qdel(plan)
			return null
		plan.object_entries += list(entry)

	var/list/claimed_turfs = list()
	for(var/list/raw_entry as anything in raw_turfs)
		var/datum/apartment_persistence_result/result = persistence_policy.sanitize_saved_finish_entry(raw_entry)
		if(result.classification != APARTMENT_PERSIST_ALLOWED)
			report_security_rejection(expected_ckey, expected_slot, plan.prepared_envelope.generation, "restore", result.reason, list())
			qdel(plan)
			return null
		var/list/entry = result.canonical_entry
		if(entry["offset_x"] < 0 || entry["offset_x"] >= bounds[APARTMENT_BOUNDS_WIDTH] || entry["offset_y"] < 0 || entry["offset_y"] >= bounds[APARTMENT_BOUNDS_HEIGHT])
			qdel(plan)
			return null
		var/turf/target_turf = locate(bottom_left.x + entry["offset_x"], bottom_left.y + entry["offset_y"], bottom_left.z)
		if(!target_turf || claimed_turfs[target_turf] || layout.classification_by_turf[target_turf] != APARTMENT_OFFSET_FINISHABLE_FLOOR)
			qdel(plan)
			return null
		var/turf/entry_type = text2path(entry["type"])
		if(!entry_type)
			qdel(plan)
			return null
		claimed_turfs[target_turf] = TRUE
		plan.turf_entries += list(list(
			"target" = target_turf,
			"type" = entry_type,
			"entry" = entry,
		))
	return plan

/// Applies one already-preflighted plan. Any unexpected Initialize()/state-application failure removes everything
/// created by this attempt and reduces every attempted finish coordinate back to permanent structural plating.
/datum/controller/subsystem/apartments/proc/restore_apartment_content(container, list/record)
	var/datum/apartment_restore_plan/plan = build_apartment_restore_plan(container, record)
	if(!plan)
		return FALSE
	if(!clear_template_placed_objects(container))
		qdel(plan)
		return FALSE
	var/list/created_objects = list()
	if(restore_apartment_turfs(container, plan) && restore_apartment_objects(container, plan, created_objects))
		qdel(plan)
		return TRUE
	QDEL_LIST(created_objects)
	rollback_apartment_restore_turfs(container, plan)
	qdel(plan)
	return FALSE

/// Recreates every saved object at its saved offset. The complete graph has already passed build_apartment_restore_plan().
/datum/controller/subsystem/apartments/proc/restore_apartment_objects(container, datum/apartment_restore_plan/plan, list/created_objects)
	var/list/bounds = resolve_apartment_bounds(container)
	if(!bounds || !plan)
		return FALSE
	var/turf/bottom_left = bounds[APARTMENT_BOUNDS_BOTTOM_LEFT]

	for(var/list/entry as anything in plan.object_entries)
		var/turf/spawn_turf = locate(bottom_left.x + entry["offset_x"], bottom_left.y + entry["offset_y"], bottom_left.z)
		if(!spawn_turf)
			return FALSE
		var/type_path = text2path(entry["type"])
		var/obj/placed = new type_path(spawn_turf)
		if(!placed || QDELETED(placed) || !persistence_policy.apply_canonical_entry(placed, entry))
			qdel(placed)
			return FALSE
		created_objects += placed
		// Same thing SSminor_mapping does after spawning satchels: COMSIG_OBJ_HIDE only fires from levelupdate(), so
		// anything placed onto an already-restored floor has to be told its tile state or it renders on top of it.
		SEND_SIGNAL(placed, COMSIG_OBJ_HIDE, spawn_turf.underfloor_accessibility)
		if(!restore_canonical_container_contents(placed, entry["contents"] || list(), created_objects))
			return FALSE

	log_game("Apartment restore: [length(plan.object_entries)] object entr[length(plan.object_entries) == 1 ? "y" : "ies"] instantiated.")
	return TRUE

/// Applies an already-sanitized child graph. Type eligibility was checked for the complete graph before this runs;
/// every reused or created child still revalidates its own get_save_vars() contract before state application.
/datum/controller/subsystem/apartments/proc/restore_canonical_container_contents(obj/container, list/contents_entries, list/created_objects)
	if(QDELETED(container))
		return FALSE
	var/list/unmatched_children = list()
	for(var/obj/existing as anything in container.contents)
		if(!QDELETED(existing))
			unmatched_children += existing
	var/list/constructor_matches = list()
	for(var/list/contained_entry as anything in contents_entries)
		var/type_path = text2path(contained_entry["type"])
		var/obj/matching_child
		for(var/obj/existing as anything in unmatched_children)
			if(existing.type == type_path)
				matching_child = existing
				break
		unmatched_children -= matching_child
		constructor_matches += list(matching_child)
	// A circuit/component cannot leave a live machine without invoking its destructive Exited() contract.
	// Reconcile exact constructor identities before touching ordinary, removable constructor stock.
	if(istype(container, /obj/machinery))
		var/obj/machinery/machine = container
		for(var/obj/existing as anything in unmatched_children)
			if(existing == machine.circuit || (existing in machine.component_parts))
				return FALSE
	for(var/obj/existing as anything in unmatched_children)
		qdel(existing)
	if(QDELETED(container))
		return FALSE
	for(var/obj/remaining as anything in container.contents)
		if(!QDELETED(remaining) && !(remaining in constructor_matches))
			return FALSE
	var/list/restored_children = list()
	var/child_ordinal = 0
	for(var/list/contained_entry as anything in contents_entries)
		child_ordinal++
		var/type_path = text2path(contained_entry["type"])
		var/obj/contained = constructor_matches[child_ordinal]
		var/reused = !!contained
		if(!contained)
			contained = new type_path(container)
		if(!contained || QDELETED(contained) || !persistence_policy.apply_canonical_entry(contained, contained_entry))
			if(!reused)
				qdel(contained)
			return FALSE
		if(!reused)
			created_objects += contained
		restored_children += contained
		// These aquarium owners consume INITIALIZED_ON for both fish tracking and tank size/weight.
		// Other containers (including wallets) still have Entered-only bookkeeping; reused children need neither.
		if(!reused && !istype(container, /obj/structure/aquarium) && !istype(container, /obj/item/fish_tank))
			container.Entered(contained, null)
		if(!restore_canonical_container_contents(contained, contained_entry["contents"] || list(), created_objects))
			return FALSE
	if(QDELETED(container))
		return FALSE
	for(var/obj/restored as anything in restored_children)
		if(QDELETED(restored) || restored.loc != container)
			return FALSE
	for(var/obj/remaining as anything in container.contents)
		if(!QDELETED(remaining) && !(remaining in restored_children))
			return FALSE
	return TRUE

/// Rebuilds every already-sanitized visible finish before furniture is instantiated.
/datum/controller/subsystem/apartments/proc/restore_apartment_turfs(container, datum/apartment_restore_plan/plan)
	var/datum/apartment_layout_policy/layout = get_apartment_layout(container)
	if(!plan || !layout)
		return FALSE

	var/list/turfs_to_replace = list()
	for(var/list/turf_entry as anything in plan.turf_entries)
		var/turf/target_turf = turf_entry["target"]
		if(target_turf.type != turf_entry["type"])
			turfs_to_replace += target_turf
	condo_atmos_prepass(turfs_to_replace)
	condo_clear_turf_self_registrations(turfs_to_replace)

	for(var/list/turf_entry as anything in plan.turf_entries)
		var/turf/target_turf = turf_entry["target"]
		var/turf/entry_type = turf_entry["type"]
		var/list/entry = turf_entry["entry"]
		var/turf/final_turf = target_turf
		if(target_turf.type != entry_type)
			// Same construction flag every wall/floor build already uses - keeps a rebuilt tile from randomly
			// depressurizing. ChangeTurf() replaces the turf instance, hence final_turf.
			final_turf = target_turf.ChangeTurf(
				entry_type,
				flags = CHANGETURF_INHERIT_AIR | CHANGETURF_INHERIT_MOUNTS | CHANGETURF_IGNORE_APARTMENT_SHELL,
			)
		if(!final_turf || !persistence_policy.apply_canonical_entry(final_turf, entry))
			return FALSE
	return layout.validate_structural_floors()

/// Trusted failure cleanup for only the finish coordinates this restore attempt was allowed to touch.
/datum/controller/subsystem/apartments/proc/rollback_apartment_restore_turfs(container, datum/apartment_restore_plan/plan)
	var/list/bounds = resolve_apartment_bounds(container)
	if(!bounds || !plan)
		return FALSE
	var/turf/bottom_left = bounds[APARTMENT_BOUNDS_BOTTOM_LEFT]
	var/list/to_replace = list()
	for(var/list/turf_entry as anything in plan.turf_entries)
		var/list/entry = turf_entry["entry"]
		var/turf/current = locate(bottom_left.x + entry["offset_x"], bottom_left.y + entry["offset_y"], bottom_left.z)
		if(current && current.type != /turf/open/floor/plating/apartment_structural)
			to_replace += current
	condo_atmos_prepass(to_replace)
	condo_clear_turf_self_registrations(to_replace)
	for(var/turf/current as anything in to_replace)
		current.ChangeTurf(
			/turf/open/floor/plating/apartment_structural,
			list(/turf/open/floor/plating/apartment_structural),
			CHANGETURF_INHERIT_AIR | CHANGETURF_INHERIT_MOUNTS | CHANGETURF_IGNORE_APARTMENT_SHELL,
		)
	var/datum/apartment_layout_policy/layout = get_apartment_layout(container)
	return layout?.validate_structural_floors()

/// Private authority captured immediately before an apartment entry prepare. A previously active container must
/// remain the exact same datum; an unloaded owner may publish one new container, but only beneath the same private
/// database/authority bytes captured here.
/datum/apartment_entry_authority
	VAR_FINAL/owner_key
	VAR_FINAL/owner_ckey
	VAR_FINAL/owner_slot_index
	VAR_FINAL/datum/weakref/database_ref
	VAR_FINAL/list/authority_snapshot
	VAR_FINAL/had_active_container = FALSE
	VAR_FINAL/datum/weakref/active_container_ref

/datum/apartment_entry_authority/New(
	datum/apartment_mob_identity/identity,
	datum/json_database/apartment_authority/database,
	list/authority,
	active_container,
)
	if(!identity || !database || !islist(authority))
		return
	owner_key = "[identity.owner_ckey]::[identity.owner_slot_index]"
	owner_ckey = identity.owner_ckey
	owner_slot_index = identity.owner_slot_index
	database_ref = WEAKREF(database)
	authority_snapshot = authority.Copy()
	had_active_container = !isnull(active_container)
	active_container_ref = active_container ? WEAKREF(active_container) : null

/datum/apartment_entry_authority/Destroy()
	database_ref = null
	authority_snapshot = null
	active_container_ref = null
	return ..()

/// Captures the private publication before prepare_apartment_reservation() can sleep. Returning an unconfigured
/// token is never valid; the empty construction exists only so focused tests can replace the external store seam.
/datum/controller/subsystem/apartments/proc/capture_apartment_entry_authority(datum/apartment_mob_identity/identity)
	if(!identity)
		return null
	var/key = owner_key(identity.owner_ckey, identity.owner_slot_index)
	var/list/authority = get_apartment_authority(identity.owner_ckey, identity.owner_slot_index)
	// get_apartment_authority() may lazily instantiate this owner's private registry. Resolve the exact registry
	// only after that lookup so a valid, not-yet-cached entitlement is not rejected at the admission boundary.
	var/datum/json_database/apartment_authority/database = key ? authority_registries[key] : null
	if(!key || !database || !authority || !authority_matches_district_assignment(authority))
		return null
	return new /datum/apartment_entry_authority(identity, database, authority, active_owned_apartments[key])

/// Reauthenticates both the captured private publication and the exact container that now owns landing_turf. No
/// yielding operation occurs between this returning TRUE and forceMove(), so a stale publication gets no move gap.
/datum/controller/subsystem/apartments/proc/revalidate_apartment_entry_authority(
	datum/apartment_entry_authority/entry_authority,
	turf/landing_turf,
)
	if(!entry_authority?.owner_key || !landing_turf || !islist(entry_authority.authority_snapshot))
		return FALSE
	var/datum/json_database/apartment_authority/database = entry_authority.database_ref?.resolve()
	if(!database || authority_registries[entry_authority.owner_key] != database)
		return FALSE
	var/list/current_authority = get_apartment_authority(entry_authority.owner_ckey, entry_authority.owner_slot_index)
	if(!current_authority || !deep_compare_list(current_authority, entry_authority.authority_snapshot) \
		|| !authority_matches_district_assignment(current_authority))
		return FALSE
	var/datum/active_container = active_owned_apartments[entry_authority.owner_key]
	if(!active_container || QDELETED(active_container))
		return FALSE
	if(entry_authority.had_active_container && entry_authority.active_container_ref?.resolve() != active_container)
		return FALSE
	if(get_apartment_landing_turf(active_container) != landing_turf)
		return FALSE
	var/datum/apartment_save_state/state = get_apartment_save_state(active_container)
	return apartment_save_state_authority_matches(state) \
		&& validate_apartment_unload_authority(entry_authority.owner_ckey, entry_authority.owner_slot_index, active_container)

/// Reserves/loads the apartment if needed and moves user into it. Used by the PDA's "go home" action and the
/// relocation queue drain. Identity plus private/container authority are checked on both sides of the yielding
/// prepare, then the move and return-location publication run without another yield.
/datum/controller/subsystem/apartments/proc/enter_owned_apartment(ckey_value, slot_index, mob/user, datum/apartment_mob_identity/identity)
	identity ||= capture_apartment_mob_identity(user)
	if(!identity?.matches_owner(ckey_value, slot_index) || !identity.is_current(user))
		return FALSE
	var/datum/apartment_entry_authority/entry_authority = capture_apartment_entry_authority(identity)
	if(!entry_authority)
		return FALSE
	var/turf/origin = get_turf(user)
	var/turf/landing_turf = prepare_apartment_reservation(identity.owner_ckey, identity.owner_slot_index)
	var/admission_is_current = landing_turf \
		&& identity.is_current(user) \
		&& revalidate_apartment_entry_authority(entry_authority, landing_turf)
	qdel(entry_authority)
	if(!admission_is_current || !user.forceMove(landing_turf))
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

		if(multiple_occupants)
			continue
		if(!sole_occupant)
			// A failed Exited() checkpoint can leave a now-empty reservation active. Retry on this already-throttled
			// sweep so one transient disk failure cannot pin a globally capped reservation for the rest of the round.
			reset_owned_apartment(current_area, bottom_left, force_unload = TRUE)
			continue
		if(!is_idle_past_threshold(sole_occupant, idle_threshold))
			continue

		// The successful transaction evacuates the occupant itself. On failure, leave both body and reservation in
		// place; a second unconditional forceMove would bypass the authenticated no-teardown guarantee.
		if(reset_owned_apartment(current_area, sole_occupant, force_unload = TRUE))
			to_chat(sole_occupant, span_warning("You've been idle too long - your apartment was saved and unloaded."))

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
		if(!district.is_loaded)
			continue
		var/list/owned_z_values = length(district.z_values) ? district.z_values : list(district.z_value)
		for(var/z_value in owned_z_values)
			if(z_value)
				loaded_district_zs["[z_value]"] = TRUE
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
