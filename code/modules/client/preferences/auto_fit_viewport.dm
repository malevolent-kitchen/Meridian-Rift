/datum/preference/toggle/auto_fit_viewport
	category = PREFERENCE_CATEGORY_GAME_PREFERENCES
	savefile_key = "auto_fit_viewport"
	savefile_identifier = PREFERENCE_PLAYER

/datum/preference/toggle/auto_fit_viewport/apply_to_client_updated(client/client, value)
	/* // @mod REMOVAL START
	INVOKE_ASYNC(client, TYPE_VERB_REF(/client, fit_viewport))
	*/ // @mod REMOVAL END
	// @mod ADDITION START - CHAT_WIDTH
	if(istype(client, /client))
		client.attempt_auto_fit_viewport()
	// @mod ADDITION END
