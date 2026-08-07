/datum/job
	/// The job's outfit that will be assigned for Vox
	var/vox_outfit = null
	/// The job's outfit that will be assigned for Akula
	var/akula_outfit = null

// CONDO_APARTMENTS: relocates an opted-in owner into their apartment shortly after they've already spawned
// normally, rather than hooking spawn-point resolution itself.
/datum/job/after_roundstart_spawn(mob/living/spawning, client/player_client)
	. = ..()
	SSapartments.try_enqueue_condo_relocation(spawning, src, player_client)

/datum/job/after_latejoin_spawn(mob/living/spawning)
	. = ..()
	SSapartments.try_enqueue_condo_relocation(spawning, src, spawning.client)
