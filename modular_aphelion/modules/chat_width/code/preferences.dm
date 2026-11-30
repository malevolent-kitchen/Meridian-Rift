/// Smallest fixed chat width, in percent of the game window. Smaller picks are raised to this.
#define CHAT_WIDTH_MINIMUM 15

/// Width of the chat and stat panel side, in percent of the game window. 0 leaves it to Auto fit viewport.
/datum/preference/numeric/chat_width
	category = PREFERENCE_CATEGORY_GAME_PREFERENCES
	savefile_key = "chat_width"
	savefile_identifier = PREFERENCE_PLAYER
	minimum = 0
	maximum = 80
	step = 5

/datum/preference/numeric/chat_width/create_default_value()
	return 0

/datum/preference/numeric/chat_width/apply_to_client(client/client, value)
	if(isnull(client) || istype(client, /datum/client_interface)) //no winset on mock clients.
		return
	if(!value)
		client.attempt_auto_fit_viewport()
		return
	// The splitter is the map's share, so the chat gets the rest.
	winset(client, SKIN_MAINWINDOW_SPLIT, "splitter=[100 - max(value, CHAT_WIDTH_MINIMUM)]")

#undef CHAT_WIDTH_MINIMUM
