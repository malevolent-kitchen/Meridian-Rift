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

	var/slot_index = spawning.mind.original_character_slot_index
	if(!get_apartment_record(player_client.ckey, slot_index))
		return

	relocation_queue += list(list(
		"mob" = WEAKREF(spawning),
		"owner_ckey" = player_client.ckey,
		"owner_slot_index" = slot_index,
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
		if(QDELETED(spawning) || !spawning?.client)
			continue // stale entry (mob gone / client disconnected) - doesn't count against the batch budget

		processed++

		var/turf/origin = get_turf(spawning)
		spawning.overlay_fullscreen("apartment_relocation", /atom/movable/screen/fullscreen/blind/apartment_loading)
		var/turf/landing_turf = prepare_apartment_reservation(entry["owner_ckey"], entry["owner_slot_index"])
		if(landing_turf && spawning.forceMove(landing_turf))
			remember_return_location(spawning, origin)
			do_sparks(3, FALSE, landing_turf)
			spawning.clear_fullscreen("apartment_relocation")
			to_chat(spawning, span_notice("Welcome home."))
			continue

		spawning.clear_fullscreen("apartment_relocation") // never leave a player's screen blacked out, success or failure
		entry["attempts"]++
		if(entry["attempts"] < APARTMENT_RELOCATION_MAX_ATTEMPTS)
			relocation_queue += list(entry)
		else
			to_chat(spawning, span_warning("Your apartment couldn't be prepared right now. Use the Real Estate app on your PDA to try again later."))

#undef APARTMENT_RELOCATION_MAX_ATTEMPTS
