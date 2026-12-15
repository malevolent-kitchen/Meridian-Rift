ADMIN_VERB(spawn_liquid, R_ADMIN, "Spawn Liquid", "Spawns an amount of chosen liquid at your current location.", ADMIN_CATEGORY_FUN)
	var/choice
	var/valid_id
	while(!valid_id)
		choice = tgui_input_text(user, "Enter the ID of the reagent you want to add.", "Search reagents", max_length = MAX_NAME_LEN)
		if(isnull(choice)) //Get me out of here!
			break
		if (!ispath(text2path(choice)))
			choice = pick_closest_path(choice, make_types_fancy(subtypesof(/datum/reagent)))
			if (ispath(choice))
				valid_id = TRUE
		else
			valid_id = TRUE
		if(!valid_id)
			to_chat(user, span_warning("A reagent with that ID doesn't exist!"))
	if(!choice)
		return
	var/volume = tgui_input_number(user, "Volume:", "Choose volume")
	if(!volume)
		return
	var/turf/epicenter = get_turf(user.mob)
	epicenter.add_liquid(choice, volume)
	message_admins("[ADMIN_LOOKUPFLW(user)] spawned liquid at [epicenter.loc] ([choice] - [volume]).")
	log_admin("[key_name(user)] spawned liquid at [epicenter.loc] ([choice] - [volume]).")

ADMIN_VERB_AND_CONTEXT_MENU(remove_liquid, R_ADMIN, "Remove liquids", "Removes all liquids in specified radius.", ADMIN_CATEGORY_GAME, /turf)
	VERB_ARG_TYPED(epicenter, VERB_ARG_TYPE_TURF, VERB_ARG_SOURCE_WORLD, /turf)
	var/range = tgui_input_number(user, "Enter range:", "Range selection", 2)

	for(var/obj/effect/abstract/liquid_turf/liquid in range(range, epicenter))
		qdel(liquid, TRUE)

	message_admins("[key_name_admin(user)] removed liquids with range [range] in [epicenter.loc.name]")
	log_game("[key_name_admin(user)] removed liquids with range [range] in [epicenter.loc.name]")

ADMIN_VERB_AND_CONTEXT_MENU(flood_here, R_ADMIN, "Flood Here to Level", "Raise water across a connected room to a fixed surface level.", ADMIN_CATEGORY_GAME, /turf)
	VERB_ARG_TYPED(epicenter, VERB_ARG_TYPE_TURF, VERB_ARG_SOURCE_WORLD, /turf)
	if(!SSliquids.region_tile(epicenter, LIQUID_HEIGHT_CONSIDER_FULL_TILE))
		to_chat(user, span_warning("Select an open floor below the maximum water level."))
		return
	var/level = tgui_input_number(user, "Surface height above deck. This floor is at [epicenter.liquid_height]. Waist height is [LIQUID_WAIST_LEVEL_HEIGHT] on a flat deck.", "Flood Here to Level", max(epicenter.liquid_height + 1, LIQUID_WAIST_LEVEL_HEIGHT), LIQUID_HEIGHT_CONSIDER_FULL_TILE, epicenter.liquid_height + 1)
	if(isnull(level))
		return
	var/count = SSliquids.flood_region(epicenter, level)
	if(!count)
		to_chat(user, span_warning("Flood cancelled. Check the room size, liquid type and existing water level. Wait for any pool splits to finish."))
		return
	message_admins("[key_name_admin(user)] flooded [count] tiles to level [level] at [ADMIN_VERBOSEJMP(epicenter)].")
	log_admin("[key_name(user)] flooded [count] tiles to level [level] at [AREACOORD(epicenter)].")

ADMIN_VERB_AND_CONTEXT_MENU(drain_area, R_ADMIN, "Drain Area", "Remove connected liquid on this deck.", ADMIN_CATEGORY_GAME, /turf)
	VERB_ARG_TYPED(epicenter, VERB_ARG_TYPE_TURF, VERB_ARG_SOURCE_WORLD, /turf)
	if(tgui_alert(user, "Remove all connected liquid on this deck at [AREACOORD(epicenter)]? This includes chemicals and fuel.", "Drain Area", list("Drain", "Cancel")) != "Drain")
		return
	var/count = SSliquids.drain_region(epicenter)
	if(!count)
		to_chat(user, span_warning("Drain cancelled. Select a wet floor in a smaller room or wait for any pool splits to finish."))
		return
	message_admins("[key_name_admin(user)] drained [count] tiles at [ADMIN_VERBOSEJMP(epicenter)].")
	log_admin("[key_name(user)] drained [count] tiles at [AREACOORD(epicenter)].")
