/// Standalone test device. The boombox uses the same playback channel.
/obj/item/streaming_radio
	name = "portable music player"
	desc = "Plays tracks from the station library. Use it in hand to select a track or playlist, or again to stop."
	icon = 'icons/obj/devices/voice.dmi'
	icon_state = "boombox"
	inhand_icon_state = "boombox"
	/// Channel for the selected track and the device restart limit.
	var/datum/item_music_source/stream = new

/obj/item/streaming_radio/Destroy(force)
	stream.stop_track()
	return ..()

/// Start a scripted track or playlist without opening the selection menu.
/obj/item/streaming_radio/proc/play_by_id(music_id)
	if(!stream.start_by_id(src, music_id))
		return FALSE
	update_appearance(UPDATE_ICON_STATE)
	return TRUE

/obj/item/streaming_radio/attack_self(mob/user, modifiers)
	if(..() || !user.is_holding(src))
		return
	if(stream.track)
		stream.stop_track()
		return TRUE
	if(!COOLDOWN_FINISHED(stream, playback_start_cooldown))
		balloon_alert(user, "player cooling down!")
		return TRUE
	var/list/song = select_item_music(src, user)
	if(!song)
		return
	if(!stream.start_track(src, song))
		balloon_alert(user, "player busy!")
	else
		update_appearance(UPDATE_ICON_STATE)
	return TRUE

/obj/item/streaming_radio/update_icon_state()
	icon_state = stream.track ? "boombox_on" : "boombox"
	return ..()
