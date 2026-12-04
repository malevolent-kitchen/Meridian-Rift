
GLOBAL_LIST_EMPTY_TYPED(interaction_instances, /datum/interaction)

/// Words for the chest tokens (%USER_BREASTS%, %TARGET_TITS%, ...) when the participant has breasts.
GLOBAL_LIST_INIT(interaction_breast_words, list(
	"BREASTS" = "breasts",
	"BREAST" = "breast",
	"TITS" = "tits",
	"BOOBS" = "boobs",
	"BOOB" = "boob",
	"CHEST" = "chest",
	"CHEST_FEEL" = "soft",
))

/// The same tokens for pecs, which replace every breast word so one template reads right for both.
GLOBAL_LIST_INIT(interaction_pec_words, list(
	"BREASTS" = "pecs",
	"BREAST" = "pec",
	"TITS" = "pecs",
	"BOOBS" = "pecs",
	"BOOB" = "pec",
	"CHEST" = "pecs",
	"CHEST_FEEL" = "firm",
))

/datum/interaction
	/// The name to be displayed in the interaction menu for this interaction
	var/name = "broken interaction"
	/// The menu label instead of `name` when the chest this interaction uses is pecs, e.g. "Pecjob". Optional.
	var/name_pecs
	/// The menu label when that chest is pecs drawn without nipples, e.g. "Kiss pecs". Falls back to `name_pecs`. Optional.
	var/name_nippleless
	/// Messages used instead of `message` when that chest is pecs drawn without nipples. Optional.
	var/list/message_nippleless
	/// Messages used instead of `user_messages` when that chest is pecs drawn without nipples. Optional.
	var/list/user_messages_nippleless
	/// Messages used instead of `target_messages` when that chest is pecs drawn without nipples. Optional.
	var/list/target_messages_nippleless
	/// The description of the interacton.
	var/description = "broken"
	/// If it can be done at a distance.
	var/distance_allowed = FALSE
	/// A list of possible messages displayed loaded by the JSON.
	var/list/message = list()
	/// A list of possible messages displayed directly to the USER.
	var/list/user_messages = list()
	/// A list of possible messages displayed directly to the TARGET.
	var/list/target_messages = list()
	/// What category this interaction will fall under in the menu.
	var/category = INTERACTION_CAT_HIDE
	/// Defines how we interact with ourselves or others.
	var/usage = INTERACTION_OTHER
	/// Does this interaction play a sound?
	var/sound_use = FALSE
	/// Does the interaction sound vary in pitch each time?
	var/sound_vary = TRUE
	/// If it plays a sound, how far does it travel?
	var/sound_range = 1
	/// Stores the sound for later.
	var/sound_cache = null
	/// Is this lewd?
	var/lewd = FALSE
	/// What parts do WE need(IMPORTANT TO GET IT TO THE CORRECT DEFINE, ORGAN SLOT)?
	var/list/user_required_parts = list()
	/// What parts do they need(IMPORTANT TO GET IT TO THE CORRECT DEFINE, ORGAN SLOT)?
	var/list/target_required_parts = list()
	/// The amount of pleasure the target receives from this interaciton.
	var/target_pleasure = 0
	/// The amount of arousal the target receives from this interaction.
	var/target_arousal = 0
	/// The amount of pain the target receives.
	var/target_pain = 0
	/// The amount of pleasure the user receives.
	var/user_pleasure = 0
	/// The amount of arousal the user receives.
	var/user_arousal = 0
	/// The amount of pain the user receives.
	var/user_pain = 0
	/// A list of possible sounds.
	var/list/sound_possible = list()
	/// What requirements does this interaction have? See defines.
	var/list/interaction_requires = list()
	/// What color should the interaction button be?
	var/color = "blue"
	/// What sexuality preference do we display for.
	var/sexuality = ""

/datum/interaction/proc/allow_act(
	mob/living/carbon/human/user,
	mob/living/carbon/human/target,
	allow_same_participant = FALSE,
	check_part_exposure = TRUE,
)
	if(target == user && usage == INTERACTION_OTHER && !allow_same_participant)
		return FALSE

	if(target != user && usage == INTERACTION_SELF)
		return FALSE

	if(length(user_required_parts))
		for(var/thing in user_required_parts)
			var/obj/item/organ/genital/required_part = user.get_organ_slot(thing)
			if(isnull(required_part) || required_part.blocked_by)
				return FALSE
			if(check_part_exposure && !required_part.is_exposed())
				return FALSE

	if(length(target_required_parts))
		for(var/thing in target_required_parts)
			var/obj/item/organ/genital/required_part = target.get_organ_slot(thing)
			if(isnull(required_part) || required_part.blocked_by)
				return FALSE
			if(check_part_exposure && !required_part.is_exposed())
				return FALSE

	for(var/requirement in interaction_requires)
		switch(requirement)
			if(INTERACTION_REQUIRE_SELF_HAND)
				if(!user.get_active_hand() && !user.has_hand_for_held_index(user.active_hand_index))
					return FALSE
			if(INTERACTION_REQUIRE_TARGET_HAND)
				if(!target.get_active_hand() && !target.has_hand_for_held_index(target.active_hand_index))
					return FALSE
			if(INTERACTION_REQUIRE_SELF_BULGE)
				if(!user.has_bulge())
					return FALSE
			if(INTERACTION_REQUIRE_TARGET_BULGE)
				if(!target.has_bulge())
					return FALSE
			if(INTERACTION_REQUIRE_SELF_POKES_OUT)
				if(!user.bulge_pokes_out())
					return FALSE
			if(INTERACTION_REQUIRE_TARGET_POKES_OUT)
				if(!target.bulge_pokes_out())
					return FALSE
			if(INTERACTION_REQUIRE_SELF_COVERED)
				if(user.bulge_pokes_out())
					return FALSE
			if(INTERACTION_REQUIRE_TARGET_COVERED)
				if(target.bulge_pokes_out())
					return FALSE
			if(INTERACTION_REQUIRE_SELF_CAGED)
				if(!user.get_blocking_device(ORGAN_SLOT_PENIS))
					return FALSE
			if(INTERACTION_REQUIRE_TARGET_CAGED)
				if(!target.get_blocking_device(ORGAN_SLOT_PENIS))
					return FALSE
			if(INTERACTION_REQUIRE_SELF_BELTED)
				if(!user.get_blocking_device(ORGAN_SLOT_VAGINA))
					return FALSE
			if(INTERACTION_REQUIRE_TARGET_BELTED)
				if(!target.get_blocking_device(ORGAN_SLOT_VAGINA))
					return FALSE
			if(INTERACTION_REQUIRE_SELF_ARM)
				if(!user.get_bodypart(BODY_ZONE_L_ARM) && !user.get_bodypart(BODY_ZONE_R_ARM))
					return FALSE
			if(INTERACTION_REQUIRE_TARGET_ARM)
				if(!target.get_bodypart(BODY_ZONE_L_ARM) && !target.get_bodypart(BODY_ZONE_R_ARM))
					return FALSE
			if(INTERACTION_REQUIRE_SELF_HALF_HARD)
				var/obj/item/organ/genital/user_penis = user.get_organ_slot(ORGAN_SLOT_PENIS)
				if(!user_penis || user_penis.blocked_by || user_penis.aroused < AROUSAL_PARTIAL)
					return FALSE
			if(INTERACTION_REQUIRE_TARGET_HALF_HARD)
				var/obj/item/organ/genital/target_penis = target.get_organ_slot(ORGAN_SLOT_PENIS)
				if(!target_penis || target_penis.blocked_by || target_penis.aroused < AROUSAL_PARTIAL)
					return FALSE
			if(INTERACTION_REQUIRE_SELF_SWEATY)
				if(!user.is_visibly_sweaty())
					return FALSE
			if(INTERACTION_REQUIRE_TARGET_SWEATY)
				if(!target.is_visibly_sweaty())
					return FALSE
			if(INTERACTION_REQUIRE_SELF_NIPPLES)
				if(!user.get_organ_slot(ORGAN_SLOT_BREASTS) || user.has_nippleless_pecs())
					return FALSE
			if(INTERACTION_REQUIRE_TARGET_NIPPLES)
				if(!target.get_organ_slot(ORGAN_SLOT_BREASTS) || target.has_nippleless_pecs())
					return FALSE

			else
				CRASH("Unimplemented interaction requirement '[requirement]'")
	return TRUE

/// Returns TRUE only while both participants can consciously take part in an interaction.
/datum/interaction/proc/participants_are_actionable(mob/living/carbon/human/user, mob/living/carbon/human/target)
	return ishuman(user) \
		&& ishuman(target) \
		&& !QDELETED(user) \
		&& !QDELETED(target) \
		&& !IS_UNCONSCIOUS_OR_CRIT(user) \
		&& !IS_UNCONSCIOUS_OR_CRIT(target) \
		&& !user.incapacitated \
		&& !target.incapacitated

/// Revalidates whichever route supplied this interaction. A null route is a plain face-to-face interaction.
/datum/interaction/proc/interaction_route_is_valid(
	datum/interaction_route/route,
	mob/living/carbon/human/user,
	mob/living/carbon/human/target,
	ignore_cooldown = FALSE,
)
	if(isnull(route))
		// In person never reaches a part that a portal is showing somewhere else.
		return (distance_allowed || user.Adjacent(target)) && !user.portal_relays_interaction(src, as_user = TRUE) && !target.portal_relays_interaction(src)
	return route.is_still_valid(src, user, target, ignore_cooldown)

/// Checks the preferences required at both execution boundaries.
/datum/interaction/proc/participants_accept_interaction(
	mob/living/carbon/human/user,
	mob/living/carbon/human/target,
	datum/interaction_route/route,
)
	if(route && !route.participants_accept(user, target))
		return FALSE
	if(!lewd)
		return TRUE
	var/datum/client_interface/user_client = GET_CLIENT(user)
	var/datum/client_interface/target_client = GET_CLIENT(target)
	if(!user_client?.prefs?.read_preference(/datum/preference/toggle/erp) \
		|| !target_client?.prefs?.read_preference(/datum/preference/toggle/erp))
		return FALSE
	return TRUE

/// Shared authority checks for the menu, immediate execution, and deferred effects.
/datum/interaction/proc/can_execute(
	mob/living/carbon/human/user,
	mob/living/carbon/human/target,
	datum/interaction_route/route = null,
	ignore_cooldown = FALSE,
)
	if(!participants_are_actionable(user, target))
		return FALSE
	if(!interaction_route_is_valid(route, user, target, ignore_cooldown))
		return FALSE
	if(!participants_accept_interaction(user, target, route))
		return FALSE
	return allow_act(
		user,
		target,
		allow_same_participant = route?.allows_same_participant(),
		check_part_exposure = !route?.validates_part_access(),
	)

/datum/interaction/proc/act(
	mob/living/carbon/human/user,
	mob/living/carbon/human/target,
	use_subtler = TRUE,
	datum/interaction_route/route = null,
)
	if(!can_execute(user, target, route))
		return FALSE
	var/user_anonymous = route?.user_is_anonymous()
	var/target_anonymous = isnull(route) ? !can_see(user, target) : route.target_is_anonymous()
	if(!message)
		message_admins("Interaction had a null message list. '[html_encode(name)]'")
		return FALSE
	if(!islist(message) && istext(message))
		message_admins("Deprecated message handling for '[html_encode(name)]'. Correct format is a list with one entry. This message will only show once.")
		message = list(message)
	// One roll picks the same beat from every channel: a list the same length as the observer pool is
	// read as aligned (index N tells the same moment in all three voices), anything else picks freely.
	var/list/message_pool = texts_for(message, message_nippleless, user, target, message_pit_hair, message_sweaty, message_pokes_out)
	var/pick_index = rand(1, length(message_pool))
	var/message_template = message_pool[pick_index]
	// %USER% is blanked here because the emote procs below already prepend the user's name.
	var/msg = format_message_for(
		message_template,
		user,
		target,
		route = route,
		omit_user = TRUE,
		target_anonymous = target_anonymous,
	)

	if(lewd)
		if(use_subtler)
			if(!user.can_send_subtler_emote())
				return FALSE
			if(!user.emote("subtler", type_override = /datum/emote/living/subtler::emote_type | EMOTE_LEWD, message = msg, intentional = TRUE))
				return FALSE
		else
			var/list/ignoring_mobs = list()
			for(var/mob/not_interested in get_hearers_in_view(DEFAULT_MESSAGE_RANGE, user))
				if(!not_interested.client?.prefs?.read_preference(/datum/preference/toggle/erp))
					ignoring_mobs += not_interested
			user.visible_message(span_purple("[user][should_have_space_before_emote(html_decode(msg)[1]) ? " " : ""][msg]"), ignored_mobs = ignoring_mobs)
			user.log_message(msg, LOG_EMOTE)
	else
		user.manual_emote(msg)

	// A line can carry its own automatic emote, like a muffled moan on the line that moans.
	if(message_auto_emotes)
		var/auto_emote = message_auto_emotes[message_template]
		if(auto_emote)
			INVOKE_ASYNC(user, TYPE_PROC_REF(/mob, emote), auto_emote)

	// Player-facing anonymity never removes the real participants from administrative logs.
	if(user_anonymous || target_anonymous)
		var/admin_msg = format_message_for(message_template, user, target, omit_user = TRUE)
		user.log_message("[admin_msg] (interaction target: [key_name(target)]; user anonymous: [user_anonymous]; target anonymous: [target_anonymous])", LOG_GAME)

	var/list/user_texts = texts_for(user_messages, user_messages_nippleless, user, target, user_messages_pit_hair, user_messages_sweaty, user_messages_pokes_out)
	if(user_texts.len)
		var/user_msg = format_message_for(
			user_texts.len == message_pool.len ? user_texts[pick_index] : pick(user_texts),
			user,
			target,
			route = route,
			target_anonymous = target_anonymous,
			recipient = user,
		)
		to_chat(user, user_msg)

	// Someone acting on themselves already got the user side message; the target side would address them twice.
	var/list/target_texts = texts_for(target_messages, target_messages_nippleless, user, target, target_messages_pit_hair, target_messages_sweaty, target_messages_pokes_out)
	if(target_texts.len && !(user == target && !user_anonymous && !target_anonymous))
		var/target_msg = format_message_for(
			target_texts.len == message_pool.len ? target_texts[pick_index] : pick(target_texts),
			user,
			target,
			user_anonymous = user_anonymous,
			recipient = target,
		)
		to_chat(target, target_msg)

	if(sound_use)
		if(!sound_possible)
			message_admins("Interaction has sound_use set to TRUE but does not set sound! '[html_encode(name)]'")
			return
		if(!islist(sound_possible) && istext(sound_possible))
			message_admins("Deprecated sound handling for '[html_encode(name)]'. Correct format is a list with one entry. This message will only show once.")
			sound_possible = list(sound_possible)
		sound_cache = pick(sound_possible)
		// The sound reaches sound_range tiles, as its JSON says or one by default.
		if(route?.muffles_sound())
			// Muffled under clothes: it fades like a worn vibrator's, and reaches no further than in person or a vibrator.
			playsound_if_pref(target, sound_cache, 50, sound_vary, min(sound_range - SOUND_RANGE, SILENCED_SOUND_EXTRARANGE), falloff_exponent = 5, pref_to_check = /datum/preference/toggle/erp/sounds)
		else if (lewd)
			playsound_if_pref(target.loc, sound_cache, 50, sound_vary, sound_range - SOUND_RANGE, pref_to_check = /datum/preference/toggle/erp/sounds)
		else
			playsound(target.loc, sound_cache, 50, sound_vary, sound_range - SOUND_RANGE, ignore_walls = FALSE)

	INVOKE_ASYNC(src, PROC_REF(apply_effects), WEAKREF(user), WEAKREF(target), route)
	return TRUE

/// Expands a message for an observer by default, or for the recipient of a private notice.
/// Anonymity takes precedence over recipient identity, including when both roles belong to one mob.
/// Placeholders match case-sensitively, exactly as templates write them, such as %USER% and %TARGET_PRONOUN_THEIR%.
/datum/interaction/proc/format_message_for(
	message_template,
	mob/living/carbon/human/user,
	mob/living/carbon/human/target,
	datum/interaction_route/route = null,
	omit_user = FALSE,
	user_anonymous = FALSE,
	target_anonymous = FALSE,
	mob/living/carbon/human/recipient = null,
)
	// Known to everyone involved as one mob acting on themselves, so objects read reflexively.
	var/self_interaction = user == target && !user_anonymous && !target_anonymous
	var/formatted_message = message_template
	for(var/role in list("USER", "TARGET"))
		var/is_user = role == "USER"
		var/mob/living/carbon/human/participant = is_user ? user : target
		var/anonymous = is_user ? user_anonymous : target_anonymous
		var/is_recipient = participant == recipient && !anonymous
		var/participant_name = "[participant]"
		if(anonymous)
			participant_name = (is_user ? null : route?.get_target_name()) || "Unknown"
		else if(is_recipient)
			participant_name = "you"
		if(is_user && omit_user)
			participant_name = ""

		var/their = is_recipient ? "your" : (anonymous ? "their" : participant.p_their())
		var/theirs = is_recipient ? "yours" : (anonymous ? "theirs" : participant.p_theirs())
		var/they = is_recipient ? "you" : (anonymous ? "they" : participant.p_they())
		var/themselves = is_recipient ? "yourself" : (anonymous ? "themselves" : participant.p_themselves())
		var/them = self_interaction ? themselves : (is_recipient ? "you" : (anonymous ? "them" : participant.p_them()))
		var/object_name = self_interaction ? themselves : participant_name
		var/possessive = "[participant_name]'s"
		if(is_recipient)
			possessive = self_interaction ? "your own" : "your"
		else if(self_interaction && !is_user)
			possessive = "[their] own"

		// Expand possessives before bare names so a recipient never becomes "you's".
		formatted_message = replacetextEx(formatted_message, "%[role]%'s", possessive)
		formatted_message = replacetextEx(formatted_message, "%[role]_CAPITAL%'s", capitalize(possessive))
		// A bare target is the object ("kisses %TARGET%"); a sentence-initial one stays the subject.
		formatted_message = replacetextEx(formatted_message, "%[role]%", is_user ? participant_name : object_name)
		formatted_message = replacetextEx(formatted_message, "%[role]_CAPITAL%", capitalize(participant_name))
		formatted_message = replacetextEx(formatted_message, "%[role]_OBJECT%", object_name)
		// Templates supply agreement explicitly; do not guess how to conjugate arbitrary prose.
		formatted_message = replacetextEx(formatted_message, "%[role]_VERB_S%", is_recipient ? "" : "s")
		formatted_message = replacetextEx(formatted_message, "%[role]_VERB_ES%", is_recipient ? "" : "es")
		formatted_message = replacetextEx(formatted_message, "%[role]_PRONOUN_THEIR%", their)
		formatted_message = replacetextEx(formatted_message, "%[role]_PRONOUN_THEIRS%", theirs)
		formatted_message = replacetextEx(formatted_message, "%[role]_PRONOUN_THEM%", them)
		formatted_message = replacetextEx(formatted_message, "%[role]_PRONOUN_THEY%", they)
		formatted_message = replacetextEx(formatted_message, "%[role]_PRONOUN_THEMSELVES%", themselves)
		// Chest words follow the participant's own chest; pecs replace every breast word.
		for(var/form, word in (participant.has_pecs() ? GLOB.interaction_pec_words : GLOB.interaction_breast_words))
			formatted_message = replacetext(formatted_message, "%[role]_[form]%", word)
		// A bulge while one shows, and what it shows through. Only looked up when a template asks.
		if(findtext(formatted_message, "%[role]_CROTCH%"))
			formatted_message = replacetext(formatted_message, "%[role]_CROTCH%", participant.has_bulge() ? "bulge" : "crotch")
		if(findtext(formatted_message, "%[role]_BULGE_COVER%"))
			formatted_message = replacetext(formatted_message, "%[role]_BULGE_COVER%", participant.bulge_cover_name())
		// The participant's armpit and bulge, with hair and sweat as adjectives. Only looked up when a template asks.
		if(findtext(formatted_message, "%[role]_ARMPIT%"))
			formatted_message = replacetext(formatted_message, "%[role]_ARMPIT%", participant.described_armpit())
		if(findtext(formatted_message, "%[role]_BULGE%"))
			formatted_message = replacetext(formatted_message, "%[role]_BULGE%", participant.described_bulge())
		// The device closing off the participant's penis, else their vagina, like "chastity cage".
		if(findtext(formatted_message, "%[role]_DEVICE%"))
			var/obj/item/device = participant.get_blocking_device(ORGAN_SLOT_PENIS) || participant.get_blocking_device(ORGAN_SLOT_VAGINA)
			formatted_message = replacetext(formatted_message, "%[role]_DEVICE%", device?.name || "chastity device")
	if(findtextEx(message_template, "%TARGET_SCENT%"))
		var/scent = target_anonymous ? null : target?.dna?.features[ERP_FLAVOR_DNA_SCENT]
		if(!istext(scent) || !length(scent))
			// No custom scent set: fall back to a possessive that follows the target's own pronouns.
			scent = (target == recipient && !target_anonymous) ? "your scent" : "[target_anonymous ? "their" : target.p_their()] scent"
		formatted_message = replacetextEx(formatted_message, "%TARGET_SCENT%", scent)
	return trim(formatted_message, INTERACTION_MAX_CHAR)

/// Whose chest this interaction is about: the user's when it needs their breasts, otherwise the target's.
/datum/interaction/proc/chest_owner(mob/living/carbon/human/user, mob/living/carbon/human/target)
	RETURN_TYPE(/mob/living/carbon/human)
	return (ORGAN_SLOT_BREASTS in user_required_parts) ? user : target

/**
 * Returns the one organ slot this interaction needs of a participant, or null when it needs none or several.
 *
 * Someone acting on themselves gets both sides' parts, since self interactions list theirs as the target's.
 *
 * Arguments:
 * - user: Who performs it.
 * - target: Who receives it.
 * - as_user: TRUE for the user's part, FALSE for the target's.
 */
/datum/interaction/proc/stimulated_slot_for(mob/living/carbon/human/user, mob/living/carbon/human/target, as_user)
	var/list/parts = as_user ? user_required_parts : target_required_parts
	if(user == target)
		parts = user_required_parts | target_required_parts
	return length(parts) == 1 ? parts[1] : null

/// The list to pick messages from: `nippleless_texts`, if given, replaces everything when that chest is pecs
/// drawn without nipples, and `pokes_out_texts` replaces everything while the bulge's penis pokes out, since
/// head-through-cloth lines no longer apply then. `sweaty_texts` and `pit_hair_texts` are extra options, added
/// to the pool while the sweaty participant is visibly sweating or the target grew physical pit hair.
/datum/interaction/proc/texts_for(list/usual, list/nippleless_texts, mob/living/carbon/human/user, mob/living/carbon/human/target, list/pit_hair_texts = null, list/sweaty_texts = null, list/pokes_out_texts = null)
	if(nippleless_texts && chest_owner(user, target)?.has_nippleless_pecs())
		return nippleless_texts
	if(length(pokes_out_texts))
		// Whose bulge the interaction is about: the user's only when it needs theirs alone.
		var/pokes_user = (INTERACTION_REQUIRE_SELF_BULGE in interaction_requires) && !(INTERACTION_REQUIRE_TARGET_BULGE in interaction_requires)
		var/mob/living/carbon/human/bulge_owner = pokes_user ? user : target
		if(bulge_owner?.bulge_pokes_out())
			return pokes_out_texts
	var/list/pool = usual
	if(length(sweaty_texts))
		var/mob/living/carbon/human/sweaty_participant = sweaty_is_user ? user : target
		if(sweaty_participant?.is_visibly_sweaty())
			pool = pool + sweaty_texts
	if(length(pit_hair_texts) && istype(target?.get_organ_slot(ORGAN_SLOT_EXTERNAL_PITS), /obj/item/organ/body_hair/pits))
		pool = pool + pit_hair_texts
	return pool

/// The menu label for these participants: `name_pecs`, or `name_nippleless`, when that chest is pecs.
/datum/interaction/proc/display_name_for(mob/living/carbon/human/user, mob/living/carbon/human/target)
	if(!name_pecs && !name_nippleless)
		return name
	var/obj/item/organ/genital/breasts/chest = chest_owner(user, target)?.get_organ_slot(ORGAN_SLOT_BREASTS)
	if(!chest?.pecs)
		return name
	return (chest.nippleless && name_nippleless) || name_pecs || name

/// Applies side effects only while the interaction's original authority remains valid.
/datum/interaction/proc/apply_effects(
	datum/weakref/user_ref,
	datum/weakref/target_ref,
	datum/interaction_route/route = null,
)
	var/mob/living/carbon/human/user = user_ref?.resolve()
	var/mob/living/carbon/human/target = target_ref?.resolve()
	// The successful caller already paid the cooldown for these queued effects.
	if(!can_execute(user, target, route, ignore_cooldown = TRUE))
		return
	if(user_pain)
		user.adjust_pain(user_pain)
	if(target_pain)
		target.adjust_pain(target_pain)
	if(!lewd)
		return
	// The part each side had stimulated decides which genitals climax, should this tip them over.
	if(user_pleasure)
		user.adjust_pleasure(user_pleasure, stimulated_slot_for(user, target, as_user = TRUE))
	if(user_arousal)
		user.adjust_arousal(user_arousal)
	if(target_pleasure)
		target.adjust_pleasure(target_pleasure, stimulated_slot_for(user, target, as_user = FALSE))
	if(target_arousal)
		target.adjust_arousal(target_arousal)
	// Each partner's scent rubs off on the other, where one gives and the other receives.
	user.leave_scent_on(target)
	target.leave_scent_on(user)
	if(user != target)
		SEND_SIGNAL(target, COMSIG_HUMAN_LEWD_INTERACTION_RECEIVED, user, src)
	route?.after_effects(user, target)

/datum/interaction/proc/load_from_json(path)
	var/fpath = path
	if(!fexists(fpath))
		message_admins("Attempted to load an interaction from json and the file does not exist")
		qdel(src)
		return FALSE
	var/file = file(fpath)
	var/list/json = json_load(file)
	name = sanitize_text(json["name"])
	load_chest_text(json)
	load_aphelion_text(json)
	description = sanitize_text(json["description"])
	distance_allowed = sanitize_integer(json["distance_allowed"], 0, 1, 0)
	message = sanitize_islist(json["message"], list("json error"))
	category = sanitize_text(json["category"])
	usage = sanitize_text(json["usage"])
	sound_use = sanitize_integer(json["sound_use"], 0, 1, 0)
	sound_range = sanitize_integer(json["sound_range"], 1, 7, 1)
	sound_vary = sanitize_integer(json["sound_vary"], 0, 1, 1)
	sound_possible = sanitize_islist(json["sound_possible"], list("json error"))
	interaction_requires = sanitize_islist(json["interaction_requires"], list())
	color = sanitize_text(json["color"])

	user_messages = sanitize_islist(json["user_messages"], list())
	user_required_parts = sanitize_islist(json["user_required_parts"], list())
	user_arousal = sanitize_integer(json["user_arousal"], 0, 100, 0)
	user_pleasure = sanitize_integer(json["user_pleasure"], 0, 100, 0)
	user_pain = sanitize_integer(json["user_pain"], 0, 100, 0)
	target_messages = sanitize_islist(json["target_messages"], list())
	target_required_parts = sanitize_islist(json["target_required_parts"], list())
	target_arousal = sanitize_integer(json["target_arousal"], 0, 100, 0)
	target_pleasure = sanitize_integer(json["target_pleasure"], 0, 100, 0)
	target_pain = sanitize_integer(json["target_pain"], 0, 100, 0)
	lewd = sanitize_integer(json["lewd"], 0, 1, 0)
	sexuality = sanitize_text(json["sexuality"])
	return TRUE

/datum/interaction/proc/json_save(path)
	var/fpath = path
	if(fexists(fpath))
		fdel(fpath)
	var/list/json = list(
		"name" = name,
		"description" = description,
		"distance_allowed" = distance_allowed,
		"message" = message,
		"category" = category,
		"usage" = usage,
		"sound_use" = sound_use,
		"sound_range" = sound_range,
		"sound_vary" = sound_vary,
		"sound_possible" = sound_possible,
		"interaction_requires" = interaction_requires,
		"color" = color,
		"user_messages" = user_messages,
		"user_required_parts" = user_required_parts,
		"user_arousal" = user_arousal,
		"user_pleasure" = user_pleasure,
		"user_pain" = user_pain,
		"target_messages" = target_messages,
		"target_required_parts" = target_required_parts,
		"target_arousal" = target_arousal,
		"target_pleasure" = target_pleasure,
		"target_pain" = target_pain,
		"lewd" = lewd,
		"sexuality" = sexuality,
	)
	save_chest_text(json)
	save_aphelion_text(json)
	var/file = file(fpath)
	WRITE_FILE(file, json_encode(json))
	return TRUE

/// Reads the optional pec and nippleless text, which both JSON loaders share.
/datum/interaction/proc/load_chest_text(list/json)
	name_pecs = json["name_pecs"] ? sanitize_text(json["name_pecs"]) : null
	name_nippleless = json["name_nippleless"] ? sanitize_text(json["name_nippleless"]) : null
	message_nippleless = sanitize_islist(json["message_nippleless"], null)
	user_messages_nippleless = sanitize_islist(json["user_messages_nippleless"], null)
	target_messages_nippleless = sanitize_islist(json["target_messages_nippleless"], null)

/// Writes back whichever optional pec and nippleless text is set.
/datum/interaction/proc/save_chest_text(list/json)
	if(name_pecs)
		json["name_pecs"] = name_pecs
	if(name_nippleless)
		json["name_nippleless"] = name_nippleless
	if(message_nippleless)
		json["message_nippleless"] = message_nippleless
	if(user_messages_nippleless)
		json["user_messages_nippleless"] = user_messages_nippleless
	if(target_messages_nippleless)
		json["target_messages_nippleless"] = target_messages_nippleless

/// Global loading procs
/proc/populate_interaction_instances()
	for(var/spath in subtypesof(/datum/interaction))
		var/datum/interaction/interaction = new spath()
		GLOB.interaction_instances[interaction.name] = interaction
	populate_interaction_jsons(INTERACTION_JSON_FOLDER)

/proc/populate_interaction_jsons(directory)
	for(var/path in pathwalk(directory, ".json"))
		if(endswith(path, ".master.json"))
			populate_interaction_jsons_master(path)
			continue
		var/datum/interaction/interaction = new()
		if(interaction.load_from_json(path))
			GLOB.interaction_instances[interaction.name] = interaction
		else message_admins("Error loading interaction from file: '[html_encode(path)]'. Inform coders.")

/proc/populate_interaction_jsons_master(path)
	if(!fexists(path))
		message_admins("We are attempting to load an interaction master without the file existing! '[path]'")
		return
	var/file = file(path)
	var/list/json = json_load(file)

	for(var/iname in json)
		if(GLOB.interaction_instances[iname])
			message_admins("Interaction Master '[html_encode(path)]' contained a duplicate interaction! '[html_encode(iname)]'")
			continue

		var/list/ijson = json[iname]
		if(ijson["name"] != iname)
			message_admins("Interaction Master '[html_encode(path)]' contained an invalid interaction! '[html_encode(iname)]'")
			continue

		var/datum/interaction/interaction = new()

		interaction.name = sanitize_text(ijson["name"])
		interaction.description = sanitize_text(ijson["description"])
		interaction.load_aphelion_text(ijson)
		interaction.load_chest_text(ijson)
		interaction.distance_allowed = sanitize_integer(ijson["distance_allowed"], 0, 1, 0)
		interaction.message = sanitize_islist(ijson["message"], list("json error"))
		interaction.category = sanitize_text(ijson["category"])
		interaction.usage = sanitize_text(ijson["usage"])
		interaction.sound_use = sanitize_integer(ijson["sound_use"], 0, 1, 0)
		interaction.sound_range = sanitize_integer(ijson["sound_range"], 1, 7, 1)
		interaction.sound_vary = sanitize_integer(ijson["sound_vary"], 0, 1, 1)
		interaction.sound_possible = sanitize_islist(ijson["sound_possible"], list("json error"))
		interaction.interaction_requires = sanitize_islist(ijson["interaction_requires"], list())
		interaction.color = sanitize_text(ijson["color"])

		interaction.user_messages = sanitize_islist(ijson["user_messages"], list())
		interaction.user_required_parts = sanitize_islist(ijson["user_required_parts"], list())
		interaction.user_arousal = sanitize_integer(ijson["user_arousal"], 0, 100, 0)
		interaction.user_pleasure = sanitize_integer(ijson["user_pleasure"], 0, 100, 0)
		interaction.user_pain = sanitize_integer(ijson["user_pain"], 0, 100, 0)
		interaction.target_messages = sanitize_islist(ijson["target_messages"], list())
		interaction.target_required_parts = sanitize_islist(ijson["target_required_parts"], list())
		interaction.target_arousal = sanitize_integer(ijson["target_arousal"], 0, 100, 0)
		interaction.target_pleasure = sanitize_integer(ijson["target_pleasure"], 0, 100, 0)
		interaction.target_pain = sanitize_integer(ijson["target_pain"], 0, 100, 0)
		interaction.lewd = sanitize_integer(ijson["lewd"], 0, 1, 0)
		interaction.sexuality = sanitize_text(ijson["sexuality"])

		GLOB.interaction_instances[iname] = interaction

ADMIN_VERB(reload_interactions, R_DEBUG, "Reload Interactions", "Force reload interactions.", ADMIN_CATEGORY_DEBUG)
	populate_interaction_instances()
