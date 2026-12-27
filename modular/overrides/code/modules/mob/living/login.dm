/// Living mob login modular extension
/mob/living/Login()
	. = ..()

	if(ckey && is_banned_from(ckey, BAN_PACIFICATION))
		ADD_TRAIT(src, TRAIT_PACIFISM, ROUNDSTART_TRAIT)

	set_ssd_indicator(FALSE)

	if(isnull(mind) || isnull(client?.prefs))
		return

	if(!CONFIG_GET(flag/disable_antag_opt_in_preferences))
		if(!mind.antag_opt_in_initialized)
			mind.update_antag_opt_in(client.prefs)
			mind.send_antag_optin_reminder()
			mind.antag_opt_in_initialized = TRUE

	if(!CONFIG_GET(flag/disable_conflict_opt_in_preferences))
		if(!mind.conflict_opt_in_initialized)
			mind.update_conflict_opt_in(client.prefs)
			mind.conflict_opt_in_initialized = TRUE
