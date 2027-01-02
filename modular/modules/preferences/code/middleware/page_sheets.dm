/// Sends the preferences window a spritesheet when one of its pages asks for it, rather than whenever the window opens.
/datum/preference_middleware/proc/send_page_sheet(sheet_type, mob/user)
	var/datum/asset/sheet = get_asset_datum(sheet_type)
	var/still_downloading = user.client?.last_asset_job > user.client?.last_completed_asset_job
	// Wait until the client has the image files. If the page gets the stylesheet first, the images stay blank.
	if(sheet.send(user) || still_downloading)
		user.client?.browse_queue_flush()
	// Making the sheet can take a while, and the window can close meanwhile.
	var/datum/tgui/ui = SStgui.get_open_ui(user, preferences)
	ui?.send_asset(sheet)
	return FALSE
