/// Whether a player of this job can be relocated into their owned apartment after spawning (see apartment_relocation_queue.dm).
/// Defaults TRUE; set FALSE on jobs whose spawn location is mechanically load-bearing, where relocating the
/// player away from it after the fact would be just as broken as never sending them there in the first place.
/datum/job/var/allow_condo_spawn = TRUE

// Jobs with bespoke get_roundstart_spawn_point()/get_latejoin_spawn_point() overrides - an AI teleported out of
// its core, or a nuke op yanked off their shuttle, breaks the role outright.
/datum/job/ai
	allow_condo_spawn = FALSE

/datum/job/human_ai
	allow_condo_spawn = FALSE

/datum/job/nuclear_operative
	allow_condo_spawn = FALSE

/datum/job/space_wizard
	allow_condo_spawn = FALSE

// No bespoke spawn point override exists for cyborgs today, but relocating one into furnished apartment space -
// with no inventory and no reason to be there - doesn't make sense mechanically or thematically.
/datum/job/cyborg
	allow_condo_spawn = FALSE
