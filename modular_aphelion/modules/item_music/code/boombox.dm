/// A removable cassette holds a reference to the selected catalog entry.
/obj/item/music_tape/server
	name = "recordable music cassette"
	desc = "Use the cassette in hand to select a track or playlist. Insert it into a Nanomusic boombox to play it."
	song_inside = null
	song_name = null
	/// Optional catalog ID for a prerecorded cassette. The player can still record over it.
	var/initial_music_id
	/// Selected track or playlist. An unavailable preset leaves the cassette blank.
	var/list/recording

/obj/item/music_tape/server/Initialize(mapload)
	. = ..()
	if(initial_music_id)
		recording = item_music_by_id(initial_music_id)

/obj/item/music_tape/server/attack_self(mob/user, modifiers)
	if(..() || !user.is_holding(src))
		return
	var/list/song = select_item_music(src, user)
	if(!song)
		return
	recording = song
	balloon_alert(user, recording["tracks"] ? "playlist selected" : "track selected")
	return TRUE

/obj/item/music_tape/server/examine(mob/user)
	. = ..()
	if(recording)
		. += span_notice("The label reads [span_boldnotice(recording["title"])].")
	else
		. += span_notice("The cassette is blank.")

/// Only a boombox that plays a server tape needs a channel.
/obj/item/boombox/var/datum/item_music_source/stream

/// Start the inserted cassette once. Two users can have the same menu open.
/obj/item/boombox/proc/play_tape(mob/living/user)
	if(active || QDELETED(tapedeck) || tapedeck.loc != src)
		return FALSE
	if(istype(tapedeck, /obj/item/music_tape/server))
		var/obj/item/music_tape/server/tape = tapedeck
		if(!tape.recording)
			balloon_alert(user, "record the tape first!")
			return FALSE
		if(!stream)
			stream = new
		if(!stream.start_track(src, tape.recording))
			balloon_alert(user, "player busy!")
			return FALSE
	else
		boombox_audio = tapedeck.song_inside
		boombox_audio.start()
	music_particles = new(src, /particles/musical_notes, PARTICLE_ATTACH_MOB)
	icon_state = "boombox_on"
	active = TRUE
	update_appearance()
	return TRUE

/obj/item/boombox/on_item_music_end()
	active = FALSE
	QDEL_NULL(music_particles)
	icon_state = "boombox"
	update_appearance()

/// Ejection, forced removal and deconstruction all pass through this hook.
/obj/item/boombox/Exited(atom/movable/gone, direction)
	. = ..()
	if(gone == tapedeck)
		stop_music()
		tapedeck = null
