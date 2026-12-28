/// Puts our headshot thumbnail at the top of [examine_list], if [user] should be shown one.
/// Call this on each silicon subtype. AIs and cyborgs append the parent's lines after their own.
/mob/living/proc/insert_examine_headshot(list/examine_list, mob/user)
	if(!user?.client?.prefs?.read_preference(/datum/preference/toggle/show_headshot_on_examine))
		return

	if(isliving(user))
		var/mob/living/living_user = user
		if(living_user.is_blind())
			return

	var/headshot_url = get_headshot_url()
	if(!headshot_url)
		return

	// The link is validated when it's set, but make sure nothing can break out of the src attribute anyway.
	var/static/regex/forbidden_characters = regex(@{"['"<> ]"})
	if(forbidden_characters.Find(headshot_url))
		return

	examine_list.Insert(1, "<span class='examine_headshot'><img src='[headshot_url]'></span>")

/// Returns the image link to use as our headshot, if we have one to show.
/mob/living/proc/get_headshot_url()
	return null

/mob/living/carbon/human/get_headshot_url()
	if(is_face_obscured())
		return null
	return dna?.features?[EXAMINE_DNA_HEADSHOT]

/mob/living/silicon/get_headshot_url()
	return client?.prefs?.read_preference(/datum/preference/text/headshot/silicon)
