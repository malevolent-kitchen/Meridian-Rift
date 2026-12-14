/// Keeps the divider between the map and the chat side where the player dragged it.
/datum/preference/toggle/remember_chat_width
	category = PREFERENCE_CATEGORY_GAME_PREFERENCES
	savefile_key = "remember_chat_width"
	savefile_identifier = PREFERENCE_PLAYER
	default_value = FALSE

/datum/preference/toggle/remember_chat_width/apply_to_client_updated(client/client, value)
	if(!istype(client, /client))
		return
	if(value)
		client.restore_chat_width()
	else
		client.attempt_auto_fit_viewport()

/// On login, wait until client.prefs is assigned and fullscreen mode has been applied.
/client/proc/restore_chat_width()
	if(!prefs.read_preference(/datum/preference/toggle/remember_chat_width))
		return
	var/remembered = prefs.read_preference(/datum/preference/numeric/chat_divider)
	if(remembered)
		winset(src, SKIN_MAINWINDOW_SPLIT, "splitter=[remembered]")

/// The remembered divider position: the map's share of the game window, in percent. 0 is nothing remembered yet.
/datum/preference/numeric/chat_divider
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_key = "chat_divider"
	savefile_identifier = PREFERENCE_PLAYER
	minimum = 0
	maximum = 100
	step = 0.1

/datum/preference/numeric/chat_divider/create_default_value()
	return 0

/// The chat panel says its pane changed size. A drag sends several of these, so save once it has stopped.
/client/proc/chat_width_resized()
	if(!prefs?.read_preference(/datum/preference/toggle/remember_chat_width))
		return
	addtimer(CALLBACK(src, PROC_REF(save_chat_divider)), 1 SECONDS, TIMER_UNIQUE|TIMER_OVERRIDE)

/// Reads where the divider is now and saves it if it moved.
/client/proc/save_chat_divider()
	var/datum/preference/numeric/chat_divider/divider = GLOB.preference_entries[/datum/preference/numeric/chat_divider]
	var/position = divider.deserialize(winget(src, SKIN_MAINWINDOW_SPLIT, "splitter"))
	// The player can turn this off while the timer or winget is pending.
	if(!position || !prefs?.read_preference(/datum/preference/toggle/remember_chat_width) || position == prefs.read_preference(divider.type))
		return
	prefs.write_preference(divider, position)
	prefs.save_preferences()
