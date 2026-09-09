// Guarded turf clearing is apartment-owned; turf.empty retains only its opt-in dispatch hook.
/datum/turf_empty_guard

/// Runs once with the frozen deepest-first deletion graph before guarded turf clearing mutates anything.
/datum/turf_empty_guard/proc/prepare_turf(turf/target_turf, list/deletion_targets)
	return TRUE

/// Owns one exact deletion attempt. Returning anything except TRUE aborts before the turf itself is replaced.
/datum/turf_empty_guard/proc/delete_target(turf/target_turf, atom/movable/target)
	qdel(target, force = TRUE)
	return QDELETED(target) ? TRUE : FALSE

/// Runs after every target was accepted and deleted, but before ChangeTurf().
/datum/turf_empty_guard/proc/finish_turf(turf/target_turf, list/deletion_targets)
	return TRUE

/// Restores any engine-owned carryover state after ChangeTurf() has completed, but before its deferred callbacks
/// can observe or mutate the replacement. Returning anything except exact TRUE aborts the guarded clear.
/datum/turf_empty_guard/proc/canonicalize_replacement_before_callbacks(turf/replacement)
	return TRUE

/// Verifies one complete, immutable footprint before a caller publishes ownership or starts clearing it. Ordinary
/// guards have no cross-coordinate state; apartment guards override this with their sealed living-arrival barrier.
/datum/turf_empty_guard/proc/footprint_is_ready(list/turf/expected_footprint)
	return TRUE

/// Opt-in provenance boundary for guarded apartment/district allocation and release. The generic guard deliberately
/// cannot authorize those transactions even though it remains source-compatible for ordinary guarded turf work.
/datum/turf_empty_guard/proc/is_secure_transaction_authority(list/turf/expected_footprint)
	return FALSE

/// Ends a successful guarded transaction without invoking qdel callbacks. Security-sensitive callers dispose the
/// now-inactive guard only after their final owner/claim compare. Generic guards are not safe retirement authority.
/datum/turf_empty_guard/proc/retire_after_success(list/turf/expected_footprint)
	return FALSE

/// Adds one guarded empty() target after every recursively contained target. A loc cycle is invalid rather than
/// permitting a partial or ambiguously ordered clear.
/turf/proc/append_guarded_empty_target(atom/movable/target, list/allowed_lookup, list/visit_state, list/deletion_targets)
	var/current_state = visit_state[target]
	if(current_state == 2)
		return TRUE
	if(current_state == 1)
		return FALSE
	visit_state[target] = 1
	for(var/atom/movable/child as anything in target.contents)
		if(!allowed_lookup[child])
			continue
		if(!append_guarded_empty_target(child, allowed_lookup, visit_state, deletion_targets))
			return FALSE
	visit_state[target] = 2
	deletion_targets += target
	return TRUE

/turf/proc/empty_apartment_guarded(turf_type=/turf/open/space, baseturf_type, list/ignore_typecache, flags, datum/turf_empty_guard/clear_guard)
	// Remove all atoms except observers, landmarks, docking ports
	var/static/list/ignored_atoms = typecacheof(list(/mob/dead, /obj/effect/landmark, /obj/docking_port))
	var/list/allowed_contents = typecache_filter_list_reverse(get_all_contents_ignoring(ignore_typecache), ignored_atoms)
	allowed_contents -= src
	if(!clear_guard)
		for(var/i in 1 to allowed_contents.len)
			var/thing = allowed_contents[i]
			qdel(thing, force=TRUE)
	else
		var/list/allowed_lookup = list()
		for(var/atom/movable/allowed_target as anything in allowed_contents)
			allowed_lookup[allowed_target] = TRUE
		var/list/visit_state = list()
		var/list/deletion_targets = list()
		for(var/atom/movable/allowed_target as anything in allowed_contents)
			if(!append_guarded_empty_target(allowed_target, allowed_lookup, visit_state, deletion_targets))
				return FALSE
		var/list/frozen_targets = deletion_targets.Copy()
		if(clear_guard.prepare_turf(src, frozen_targets.Copy()) != TRUE)
			return FALSE
		for(var/atom/movable/target as anything in frozen_targets)
			if(QDELETED(target) || clear_guard.delete_target(src, target) != TRUE)
				return FALSE
		if(clear_guard.finish_turf(src, frozen_targets.Copy()) != TRUE)
			return FALSE

	if(turf_type)
		// Guarded reservation work must not let COMSIG_TURF_CHANGE's nominally post-change work outlive the
		// transaction which validates this coordinate. The ordinary path supplies no list and retains ChangeTurf's
		// historical InvokeAsync behavior.
		var/list/deferred_post_change_callbacks = clear_guard ? list() : null
		var/turf/new_turf = ChangeTurf(turf_type, baseturf_type, flags, deferred_post_change_callbacks)
		if(clear_guard && !new_turf)
			return FALSE
		if(clear_guard)
			if(clear_guard.canonicalize_replacement_before_callbacks(new_turf) != TRUE)
				return FALSE
			var/guarded_blocks_air = new_turf.blocks_air
			// Do not return to the reservation's exact postcondition checks until every callback has settled.
			for(var/datum/callback/callback as anything in deferred_post_change_callbacks)
				callback.Invoke(new_turf)
			if(new_turf.blocks_air != guarded_blocks_air)
				// Reject the callback mutation, but first restore the pre-callback isolation contract so the failed,
				// still-withheld coordinate cannot join atmos while its owner moves it into recovery.
				new_turf.blocks_air = guarded_blocks_air
				SSair.remove_from_active(new_turf)
				CALCULATE_ADJACENT_TURFS(new_turf, KILL_EXCITED)
				return FALSE
		SSair.remove_from_active(new_turf)
		CALCULATE_ADJACENT_TURFS(new_turf, KILL_EXCITED)
		if(clear_guard)
			return new_turf
	if(clear_guard)
		return TRUE
