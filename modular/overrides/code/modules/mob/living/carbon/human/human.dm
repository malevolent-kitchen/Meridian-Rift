/mob/living/carbon/human/Initialize(mapload)
	. = ..()
	mob_examine_panel = new(src) //create the datum
	AddComponent(/datum/component/interactable)
	//Removing ERP IC verbs depending on config
	if(CONFIG_GET(flag/disable_erp_preferences))
		UNASSIGN_GAME_VERB(src, /mob/living/carbon/human, toggle_genitals)
		UNASSIGN_GAME_VERB(src, /mob/living/carbon/human, toggle_arousal)
	if(CONFIG_GET(flag/disable_erp_preferences))
		UNASSIGN_GAME_VERB(src, /mob/living/carbon/human, climax_verb)
	if(CONFIG_GET(flag/disable_lewd_items))
		UNASSIGN_GAME_VERB(src, /mob/living/carbon/human, safeword)
	// Give a random voice to humans created without a client.
	if(!client)
		set_blooper(src, pick(GLOB.blooper_list))
		blooper_pitch = BLOOPER_PITCH_RAND(gender)
		blooper_pitch_range = BLOOPER_VARIANCE_RAND
		blooper_speed = rand(BLOOPER_DEFAULT_MINSPEED, BLOOPER_DEFAULT_MAXSPEED)

/mob/living/carbon/human/Destroy()
	QDEL_NULL(mob_examine_panel)
	QDEL_NULL(genital_layering_panel)

	if(held_left)
		held_left.UnregisterSignal(src, COMSIG_ATOM_DIR_CHANGE)
		QDEL_NULL(held_left)
	if(held_right)
		held_right.UnregisterSignal(src, COMSIG_ATOM_DIR_CHANGE)
		QDEL_NULL(held_right)
	return ..()

// Gloves take priority over a suit when both restrain the wearer.
/mob/living/carbon/human/resist_restraints()
	if(gloves?.breakouttime)
		changeNext_move(gloves.resist_cooldown)
		last_special = world.time + gloves.resist_cooldown
		cuff_resist(gloves)
	else if(wear_suit?.breakouttime)
		changeNext_move(wear_suit.resist_cooldown)
		last_special = world.time + wear_suit.resist_cooldown
		cuff_resist(wear_suit)
	else
		return ..()
