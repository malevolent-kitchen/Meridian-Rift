/// Over the bubble a character's organs give them, under one from something they wear.
#define BUBBLE_ICON_PRIORITY_CHARACTER 1.5
/// Nothing picked: the character's organs decide.
#define SPEECH_BUBBLE_NATURAL "natural"

/// The bubble beside a character's head as they type, and as they speak to players without runechat.
/datum/preference/choiced/speech_bubble
	category = PREFERENCE_CATEGORY_NON_CONTEXTUAL
	savefile_identifier = PREFERENCE_CHARACTER
	savefile_key = "speech_bubble"
	should_update_preview = FALSE
	can_randomize = FALSE
	should_generate_icons = TRUE

/// Every bubble, by its icon states without the number at their end.
/datum/preference/choiced/speech_bubble/init_possible_values()
	return list(
		SPEECH_BUBBLE_NATURAL,
		"default",
		"robot",
		"machine",
		"holo",
		"guardian",
		"alien",
		"slime",
		"blob",
		"fish",
		"lawyer",
		"moth",
		"spider",
		"vox",
		"lizard",
		"gingerbread",
		"diona",
		"cat",
		"dog",
		"mouse",
		"fox",
		"shark",
		"beetle",
		"feather",
		"goblin",
		"pal",
		"glitch",
	)

/datum/preference/choiced/speech_bubble/create_default_value()
	return SPEECH_BUBBLE_NATURAL

/// A bubble's first picture, in the frame that stands longest: the one with every dot. Cut to where the bubble is.
/datum/preference/choiced/speech_bubble/icon_for(value)
	// The page shows the species' own for this one
	var/bubble = value == SPEECH_BUBBLE_NATURAL ? "default" : value
	var/file = get_speech_bubble_file(bubble)
	var/list/delays = get_frame_delays(file, "[bubble]0")
	var/longest = 1
	for(var/frame in 2 to length(delays))
		if(delays[frame] >= delays[longest])
			longest = frame
	var/datum/universal_icon/picture = uni_icon(file, "[bubble]0", frame = longest)
	return picture.crop(14, 13, 45, 44)

/// Adds each bubble's icon file and how long the frames of its four pictures stand, so the page plays them as the game does.
/datum/preference/choiced/speech_bubble/compile_constant_data()
	var/list/data = ..()
	// The rest are called what their icon states are.
	data[CHOICED_PREFERENCE_DISPLAY_NAMES] = list(
		SPEECH_BUBBLE_NATURAL = "Species default",
		"default" = "Plain",
		"holo" = "Hologram",
	)

	var/list/files = list()
	for(var/bubble in get_choices() - SPEECH_BUBBLE_NATURAL)
		var/file = get_speech_bubble_file(bubble)
		var/list/times = list()
		for(var/number in 0 to 3)
			times += get_frame_times(file, "[bubble][number]")
		LAZYSET(files["[file]"], bubble, times.Join("|"))
	data["files"] = files
	return data

/// How long each frame of a picture stands, in tenths of a second. Null for a still.
/datum/preference/choiced/speech_bubble/proc/get_frame_delays(file, picture)
	for(var/list/state as anything in icon_metadata(file)["states"])
		if(state["name"] != picture)
			continue
		var/list/delays = state["delay"]
		if(state["loop_count"] == 1) // It stays on its last frame.
			delays = delays.Copy()
			delays[length(delays)] = 1 MINUTES
		return delays

/// The same as text: "3,1x4" is one of 3 and four of 1. A still has nothing.
/datum/preference/choiced/speech_bubble/proc/get_frame_times(file, picture)
	var/list/delays = get_frame_delays(file, picture)
	var/list/runs = list()
	var/count = 0
	for(var/frame in 1 to length(delays))
		count++
		if(frame < length(delays) && delays[frame] == delays[frame + 1])
			continue
		runs += count > 1 ? "[delays[frame]]x[count]" : "[delays[frame]]"
		count = 0
	return runs.Join(",")

/datum/preference/choiced/speech_bubble/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	// The preview keeps the one its organs give it, which the page shows as the species default.
	if(isdummy(target))
		return
	if(value == SPEECH_BUBBLE_NATURAL)
		qdel(target.GetComponent(/datum/component/bubble_icon_override/character))
	else
		target.AddComponent(/datum/component/bubble_icon_override/character, value)

/// The icon file a bubble's pictures are in.
/proc/get_speech_bubble_file(bubble_icon)
	var/static/own_file = 'modular/modules/speech_bubbles/icons/speech_bubbles.dmi'
	return icon_exists(own_file, "[bubble_icon]0") ? own_file : 'icons/mob/effects/talk.dmi'

/// The bubble this mob speaks with while it doesn't sign.
/mob/living/proc/get_spoken_bubble_icon()
	var/list/holder = list(null)
	SEND_SIGNAL(src, COMSIG_GET_BUBBLE_ICON, holder)
	return holder[1] || initial(bubble_icon)

/// Signing has a bubble of its own, whatever is put on or taken off meanwhile.
/datum/component/bubble_icon_override/get_bubble_icon(mob/living/target)
	if(!HAS_TRAIT(target, TRAIT_SIGN_LANG))
		..()

/// The bubble a character picked. It's on the character itself, so it's back once a worn one is off.
/datum/component/bubble_icon_override/character
	dupe_mode = COMPONENT_DUPE_HIGHLANDER
	priority = BUBBLE_ICON_PRIORITY_CHARACTER

/datum/component/bubble_icon_override/character/Initialize(bubble_icon)
	if(!isliving(parent))
		return COMPONENT_INCOMPATIBLE
	src.bubble_icon = bubble_icon

/datum/component/bubble_icon_override/character/RegisterWithParent()
	register_owner(parent)

/datum/component/bubble_icon_override/character/UnregisterFromParent()
	unregister_owner(parent)

/datum/preference_middleware/character_preview
	/// The species' bubble the page was last told of.
	var/bubble_on_page

/// Adds the bubble the preview's organs give it, with a new drawing and when it changes without one.
/datum/preference_middleware/character_preview/add_preview_answer(list/update)
	var/bubble = preferences?.character_preview_view?.body?.bubble_icon
	if(bubble == bubble_on_page && !update["character_preview"])
		return
	bubble_on_page = bubble
	update["species_bubble"] = bubble

#undef BUBBLE_ICON_PRIORITY_CHARACTER
#undef SPEECH_BUBBLE_NATURAL
