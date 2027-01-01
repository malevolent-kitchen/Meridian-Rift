/datum/preference/toggle/sound_eating
	category = PREFERENCE_CATEGORY_GAME_PREFERENCES
	savefile_key = "sound_eating"
	savefile_identifier = PREFERENCE_PLAYER

/datum/preference/toggle/sound_heartbeat
	category = PREFERENCE_CATEGORY_GAME_PREFERENCES
	savefile_key = "sound_heartbeat"
	savefile_identifier = PREFERENCE_PLAYER

/// Only players who mute heartbeats need a file lookup on each sound.
/client/var/list/muted_heartbeats

/datum/preference/toggle/sound_heartbeat/apply_to_client(client/client, value)
	if(!istype(client))
		return
	var/static/list/heartbeat_sounds = list(
		'sound/effects/health/slowbeat.ogg' = TRUE,
		'sound/effects/health/fastbeat.ogg' = TRUE,
		'sound/effects/singlebeat.ogg' = TRUE,
		'sound/effects/heart_beat.ogg' = TRUE,
		'modular/modules/mold/sound/effects/heart_beat_loop3.ogg' = TRUE,
	)
	var/list/previous = client.muted_heartbeats
	client.muted_heartbeats = value ? null : heartbeat_sounds
	if(!client.mob || previous == client.muted_heartbeats)
		return
	if(value)
		// Resume crit audio without repeating the chat warning.
		if(client.mob.stat != SOFT_CRIT && client.mob.stat != HARD_CRIT)
			return
		var/obj/item/organ/heart/heart = client.mob.get_organ_slot(ORGAN_SLOT_HEART)
		if(heart?.beat && heart.owner?.needs_heart() && !(heart.organ_flags & ORGAN_FAILING))
			client.mob.play_heartbeat_loop(heart.beat)
		return

	client.stop_heartbeat_sounds()

/// Nearby heartbeats use other channels and can last over two minutes.
/client/proc/stop_heartbeat_sounds()
	set waitfor = FALSE
	mob.stop_sound_channel(CHANNEL_HEARTBEAT)
	for(var/sound/playing in SoundQuery())
		if(playing.channel && muted_heartbeats?[playing.file])
			mob?.stop_sound_channel(playing.channel)

/mob/proc/play_heartbeat_loop(beat, volume = 40)
	if(!client || client.muted_heartbeats)
		return
	var/beat_sound = beat == BEAT_SLOW ? 'sound/effects/health/slowbeat.ogg' : 'sound/effects/health/fastbeat.ogg'
	SEND_SOUND(src, sound(beat_sound, repeat = TRUE, channel = CHANNEL_HEARTBEAT, volume = volume))

/datum/preference/toggle/sound_loopalarm
	category = PREFERENCE_CATEGORY_GAME_PREFERENCES
	savefile_key = "sound_loopalarm"
	savefile_identifier = PREFERENCE_PLAYER

/datum/preference/toggle/sound_lobby_join_continue
	category = PREFERENCE_CATEGORY_GAME_PREFERENCES
	savefile_key = "sound_lobby_join_continue"
	savefile_identifier = PREFERENCE_PLAYER
	default_value = FALSE
