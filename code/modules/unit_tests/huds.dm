/// Tests huds are applied and removed correctly when relevant traits are added/removed
/datum/unit_test/huds

/datum/unit_test/huds/Run()
	var/datum/atom_hud/testhud = GLOB.huds[GLOB.trait_to_hud[TRAIT_SECURITY_HUD]]
	var/mob/living/carbon/human/consistent/dummy = allocate(__IMPLIED_TYPE__)

	ADD_TRAIT(dummy, TRAIT_SECURITY_HUD, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT(!!testhud.hud_users_all_z_levels[dummy], "HUD not applied when trait of HUD was added")

	ADD_TRAIT(dummy, TRAIT_BLOCK_SECHUD, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT(!testhud.hud_users_all_z_levels[dummy], "HUD not removed when trait blocking HUD was added")

	REMOVE_TRAIT(dummy, TRAIT_BLOCK_SECHUD, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT(!!testhud.hud_users_all_z_levels[dummy], "HUD not reapplied when trait blocking HUD was removed")

	REMOVE_TRAIT(dummy, TRAIT_SECURITY_HUD, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT(!testhud.hud_users_all_z_levels[dummy], "HUD not removed when trait of HUD was removed")

///We're gonna give every HUD type to a mob to see if they are missing action intent/health doll.
///This destroys the HUD of the mob we're using (but it doesn't matter cause it's a test)
/datum/unit_test/verify_basic_huds

/datum/unit_test/verify_basic_huds/Run()
	var/list/huds_by_type = list() // APHELION EDIT ADDITION - Mobs of the same HUD type share one
	for(var/mob/living/basic/mobs as anything in subtypesof(/mob/living/basic))
		if(mobs::abstract_type == mobs)
			continue
		/* // APHELION EDIT REMOVAL START
		var/mob/living/basic/dummy = allocate(mobs)
		var/mob_hud_type = mobs::hud_type
		var/datum/hud/initialized_hud = new mob_hud_type(dummy)
		*/ // APHELION EDIT REMOVAL END
		// APHELION EDIT ADDITION START - Only HUDs without an intent button need each mob's combat lock
		var/mob_hud_type = mobs::hud_type
		var/datum/hud/initialized_hud = huds_by_type[mob_hud_type]
		if(initialized_hud && initialized_hud.screen_objects[HUD_MOB_INTENTS])
			continue
		var/mob/living/basic/dummy = allocate(mobs)
		if(!initialized_hud)
			initialized_hud = new mob_hud_type(dummy)
			huds_by_type[mob_hud_type] = initialized_hud
		// APHELION EDIT ADDITION END
		//mobs that don't use combat mode don't need it.
		var/atom/movable/screen/action_intent = initialized_hud.screen_objects[HUD_MOB_INTENTS]
		if(!HAS_TRAIT(dummy, TRAIT_COMBAT_MODE_LOCK) && isnull(action_intent))
			TEST_FAIL("[dummy] using [initialized_hud.type] does not have an Action Intent.")
		//Mobs that need a health indicator should have at least a healthdoll or healths.
		var/atom/movable/screen/healthdoll/healthdoll = initialized_hud.screen_objects[HUD_MOB_HEALTHDOLL]
		var/atom/movable/screen/healths/healths = initialized_hud.screen_objects[HUD_MOB_HEALTH]
		if(initialized_hud.needs_health_indicator && isnull(healthdoll) && isnull(healths))
			TEST_FAIL("[dummy] using [initialized_hud.type] does not have a Health Doll or Health HUD.")
		qdel(dummy) // APHELION EDIT ADDITION - Each mob left on the turf slows down the next one
	/* // APHELION EDIT REMOVAL START
		//Because we're not setting hud_used, the HUD doesn't delete with the mob, let's clear it here.
		qdel(initialized_hud)
	*/ // APHELION EDIT REMOVAL END
	// APHELION EDIT ADDITION START - Delete the shared HUDs after checking all mobs.
	QDEL_LIST_ASSOC_VAL(huds_by_type)
	// APHELION EDIT ADDITION END
