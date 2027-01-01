/// The volume play_ambience() plays at
#define AMBIENCE_VOLUME 27
/// The volume the heart loops at in crit
#define HEARTBEAT_LOOP_VOLUME 40

/// Sound files that have their own volume preference, so that playsound() callers don't need to pass it
GLOBAL_LIST_INIT(sound_file_preferences, list(
	'modular/modules/mold/sound/effects/heart_beat_loop3.ogg' = /datum/preference/numeric/volume/sound_heartbeat_volume,
	'sound/effects/health/fastbeat.ogg' = /datum/preference/numeric/volume/sound_heartbeat_volume,
	'sound/effects/health/slowbeat.ogg' = /datum/preference/numeric/volume/sound_heartbeat_volume,
	'sound/effects/heart_beat.ogg' = /datum/preference/numeric/volume/sound_heartbeat_volume,
	'sound/effects/singlebeat.ogg' = /datum/preference/numeric/volume/sound_heartbeat_volume,
))

/datum/preference/numeric/volume/sound_ambience_volume/apply_to_client_updated(client/client, value)
	. = ..()
	// Otherwise the slider does nothing until the next track
	if(value)
		client.mob?.set_sound_channel_volume(CHANNEL_AMBIENCE, AMBIENCE_VOLUME * value / 100)
	else
		client.mob?.stop_sound_channel(CHANNEL_AMBIENCE)

/datum/preference/toggle/sound_eating
	category = PREFERENCE_CATEGORY_GAME_PREFERENCES
	savefile_key = "sound_eating"
	savefile_identifier = PREFERENCE_PLAYER

/datum/preference/numeric/volume/sound_heartbeat_volume
	category = PREFERENCE_CATEGORY_GAME_PREFERENCES
	savefile_key = "sound_heartbeat_volume"
	savefile_identifier = PREFERENCE_PLAYER

/datum/preference/numeric/volume/sound_heartbeat_volume/apply_to_client_updated(client/client, value)
	client.mob?.set_sound_channel_volume(CHANNEL_HEARTBEAT, HEARTBEAT_LOOP_VOLUME * value / 100)

/// Returns the volume of a heartbeat we play with SEND_SOUND(), since that skips sound_file_preferences
/proc/heartbeat_volume(mob/listener, volume)
	return volume * listener.client?.prefs.read_preference(/datum/preference/numeric/volume/sound_heartbeat_volume) / 100

/datum/preference/toggle/sound_loopalarm
	category = PREFERENCE_CATEGORY_GAME_PREFERENCES
	savefile_key = "sound_loopalarm"
	savefile_identifier = PREFERENCE_PLAYER

/datum/preference/toggle/sound_lobby_join_continue
	category = PREFERENCE_CATEGORY_GAME_PREFERENCES
	savefile_key = "sound_lobby_join_continue"
	savefile_identifier = PREFERENCE_PLAYER
	default_value = FALSE

#undef AMBIENCE_VOLUME
#undef HEARTBEAT_LOOP_VOLUME
