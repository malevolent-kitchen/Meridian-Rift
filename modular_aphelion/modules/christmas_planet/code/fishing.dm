/datum/award/achievement/misc/yule_log
	name = "Yule Never Believe What I Caught"
	desc = "Reeled in a Yule Log."
	database_id = "Yule Log Caught"
	icon = 'modular_aphelion/modules/christmas_planet/icons/achievements.dmi'
	icon_state = "yule_log"

/// The only way to fish these waters is to visit the hole in the clearing.
/datum/fish_source/ice_fishing/christmas_lake
	catalog_description = null
	fish_source_flags = FISH_SOURCE_FLAG_FIXED_TABLE | FISH_SOURCE_FLAG_NO_BLUESPACE_ROD | FISH_SOURCE_FLAG_EXPLOSIVE_NONE
	fishing_difficulty = FISHING_DEFAULT_DIFFICULTY + 15
	wait_time_range = list(20 SECONDS, 45 SECONDS)
	fish_table = list(
		/obj/item/fish/arctic_char = 22,
		/obj/item/fish/candlefin_smelt = 20,
		/obj/item/fish/sockeye_salmon = 18,
		/obj/item/fish/perch = 16,
		/obj/item/fish/pike = 8,
		FISHING_DUD = 8,
		/obj/item/fish/aurora_trout = 6,
		/obj/item/fish/yule_log = 3,
	)

/datum/fish_source/ice_fishing/christmas_lake/dispense_reward(reward_path, mob/fisherman, atom/fishing_spot, obj/item/fishing_rod/rod)
	. = ..()
	if(istype(., /obj/item/fish/yule_log))
		fisherman.client?.give_award(/datum/award/achievement/misc/yule_log, fisherman)

/datum/component/fishing_spot/christmas_lake
	challenge_type = /datum/fishing_challenge/christmas_lake

/// Each visitor keeps their own line in the water between bites.
/datum/fishing_challenge/christmas_lake
	skip_easy_fights = FALSE

/datum/fishing_challenge/christmas_lake/start(mob/living/user)
	// Lures still select fish, but nobody needs to spin one while chatting.
	float.spin_frequency = null
	wait_time_range = fish_source.wait_time_range
	return ..()

/datum/fishing_challenge/christmas_lake/notify_bite()
	var/obj/effect/temp_visual/christmas_surprise/bite = new
	bite.vis_flags = VIS_INHERIT_PLANE
	user.vis_contents += bite
	user.playsound_local(get_turf(location), 'modular_aphelion/modules/christmas_planet/sound/fish_bite.ogg', 25, FALSE)
	next_phase_timer = addtimer(CALLBACK(src, PROC_REF(start_baiting_phase)), 15 SECONDS, TIMER_STOPPABLE|TIMER_DELETE_ME)

/datum/fishing_challenge/christmas_lake/handle_click(mob/living/source, atom/target, list/modifiers)
	if(istype(target, /atom/movable/screen) || (!isturf(target) && !isturf(target?.loc)))
		return
	if(!LAZYACCESS(modifiers, LEFT_CLICK) && !LAZYACCESS(modifiers, RIGHT_CLICK))
		return
	// Integrated rods have no active hand. Keep their original click on the hole.
	if(used_rod.internal && (target != location || !LAZYACCESS(modifiers, LEFT_CLICK)))
		return
	return ..()

/datum/fishing_challenge/christmas_lake/handle_rod_click(atom/target, list/modifiers, biting)
	if(LAZYACCESS(modifiers, RIGHT_CLICK))
		interrupt()
		return
	if(!biting)
		return
	if(reward_path != /obj/item/fish/aurora_trout && reward_path != /obj/item/fish/yule_log)
		complete(TRUE)
		return
	// Give the whole bite window the same starting progress.
	start_minigame_phase(auto_reel = TRUE)
