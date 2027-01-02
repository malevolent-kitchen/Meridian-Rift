/// Sends the loadout page its catalogue and its worn pictures, each when the page asks for it.
/datum/preference_middleware/loadout_page
	action_delegations = list(
		"loadout_catalogue" = PROC_REF(send_catalogue),
		"loadout_worn_sprites" = PROC_REF(send_worn_sprites),
	)

/datum/preference_middleware/loadout_page/proc/send_catalogue(list/params, mob/user)
	var/datum/asset/json/loadout_catalogue/catalogue = get_asset_datum(/datum/asset/json/loadout_catalogue)
	// The file has to arrive before the page hears where it is.
	if(catalogue.send(user))
		user.client?.browse_queue_flush()
	var/datum/tgui/ui = SStgui.get_open_ui(user, preferences)
	ui?.send_update(list("loadout_catalogue" = list(
		"url" = SSassets.transport.get_asset_url("[catalogue.name].json"),
		"version" = catalogue.version,
	)))
	return FALSE

/datum/preference_middleware/loadout_page/proc/send_worn_sprites(list/params, mob/user)
	return send_page_sheet(/datum/asset/spritesheet_batched/loadout_worn, user)
