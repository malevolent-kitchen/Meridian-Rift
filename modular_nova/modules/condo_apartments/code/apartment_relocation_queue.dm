/// How many times one queued relocation may fail (reservation ceiling saturated, etc.) before being dropped with
/// a pointer at the PDA app instead of retrying forever.
#define APARTMENT_RELOCATION_MAX_ATTEMPTS 3

/// Solid black loading overlay shown only for the brief span one relocation is actively being processed, never for
/// the whole time a player is merely waiting in the queue.
/atom/movable/screen/fullscreen/blind/apartment_loading

/atom/movable/screen/fullscreen/blind/apartment_loading/Initialize(mapload)
	. = ..()
	maptext = MAPTEXT("Preparing your apartment...")

/// Called after a player already has a normal, playable mob - only enqueues, never does reservation/template-load
/// work itself, so this is always fire-and-forget relative to spawning.
/datum/controller/subsystem/apartments/proc/try_enqueue_condo_relocation(mob/living/spawning, datum/job/job, client/player_client)
	if(!player_client || !job || !spawning?.mind)
		return
	if(!job.allow_condo_spawn)
		return
	if(!player_client.prefs?.read_preference(/datum/preference/toggle/spawn_in_apartment))
		return

	var/datum/apartment_mob_identity/identity = capture_apartment_mob_identity(spawning, player_client)
	if(!identity || !identity.matches_owner(player_client.ckey, identity.owner_slot_index) \
		|| !get_apartment_record(identity.owner_ckey, identity.owner_slot_index))
		qdel(identity)
		return

	relocation_queue += list(list(
		"mob" = WEAKREF(spawning),
		"identity" = identity,
		"owner_ckey" = identity.owner_ckey,
		"owner_slot_index" = identity.owner_slot_index,
		"attempts" = 0,
	))
	to_chat(spawning, span_notice("Your apartment is being prepared - you'll be relocated there shortly."))

/// Drains a bounded number of entries from the front of the queue every fire(), spreading a roundstart join burst's
/// cost over minutes instead of spiking it onto character creation.
/datum/controller/subsystem/apartments/proc/process_relocation_queue()
	var/max_per_drain = CONFIG_GET(number/apartment_relocations_per_drain)
	var/processed = 0

	while(processed < max_per_drain && length(relocation_queue))
		var/list/entry = popleft(relocation_queue)

		var/datum/weakref/mob_ref = entry["mob"]
		var/mob/living/spawning = mob_ref?.resolve()
		if(QDELETED(spawning) || !GET_CLIENT(spawning))
			qdel(entry["identity"])
			continue // stale entry (mob gone / client disconnected) - doesn't count against the batch budget

		var/datum/apartment_mob_identity/identity = entry["identity"]
		if(!identity)
			// Compatibility for already-queued/focused-test entries created before immutable captures were added. The
			// legacy scalar tuple is accepted only when it exactly matches a fresh capture of the current controller.
			identity = capture_apartment_mob_identity(spawning, GET_CLIENT(spawning))
			if(!identity?.matches_owner(entry["owner_ckey"], entry["owner_slot_index"]))
				qdel(identity)
				continue
			entry["identity"] = identity
		if(!identity.matches_owner(entry["owner_ckey"], entry["owner_slot_index"]) || !identity.is_current(spawning))
			qdel(identity)
			continue

		processed++

		spawning.overlay_fullscreen("apartment_relocation", /atom/movable/screen/fullscreen/blind/apartment_loading)
		if(enter_owned_apartment(identity.owner_ckey, identity.owner_slot_index, spawning, identity))
			spawning.clear_fullscreen("apartment_relocation")
			to_chat(spawning, span_notice("Welcome home."))
			qdel(identity)
			continue

		spawning.clear_fullscreen("apartment_relocation") // never leave a player's screen blacked out, success or failure
		if(!identity.is_current(spawning))
			qdel(identity)
			continue // authority drift is permanent for this capture; never retry it under the obsolete tuple
		entry["attempts"]++
		if(entry["attempts"] < APARTMENT_RELOCATION_MAX_ATTEMPTS)
			relocation_queue += list(entry)
		else
			to_chat(spawning, span_warning("Your apartment couldn't be prepared right now. Use the Real Estate app on your PDA to try again later."))
			qdel(identity)

#undef APARTMENT_RELOCATION_MAX_ATTEMPTS
