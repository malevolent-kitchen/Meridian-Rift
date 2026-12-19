/turf/open/floor/christmas_lake/fishing_hole
	name = "ice fishing hole"
	desc = "A hole in the ice, for catching fish!"

/turf/open/floor/christmas_lake/fishing_hole/Initialize(mapload)
	. = ..()
	AddComponent(/datum/component/fishing_spot/christmas_lake, GLOB.preset_fish_sources[/datum/fish_source/ice_fishing/christmas_lake])
	ADD_TRAIT(src, TRAIT_CATCH_AND_RELEASE, INNATE_TRAIT)
	ADD_TRAIT(src, TRAIT_UNLINKABLE_FISHING_SPOT, INNATE_TRAIT)
	add_overlay(mutable_appearance('modular_aphelion/modules/christmas_planet/icons/fishing_nook.dmi', "hole", HIGH_TURF_LAYER, src, FLOOR_PLANE))

/turf/open/floor/christmas_lake/fishing_hole/examine(mob/user)
	. = ..()
	. += span_info("Cast here and listen for a plop. When the ! appears over your head, you have 15 seconds to respond. Miss a bite? Not to worry, there'll be more.")
	. += span_info("With your rod in your active hand, [EXAMINE_HINT("left-click")] anywhere in the world to hook a bite or [EXAMINE_HINT("right-click")] to reel in and stop fishing.")
	. += span_info("The local trout love [EXAMINE_HINT("cranberries")]. Look for frosted vines by the pond.")

/obj/structure/chair/stool/christmas_lake
	name = "wooden fishing stool"
	desc = "For those who can't stand fishing."
	icon = 'modular_aphelion/modules/christmas_planet/icons/fishing_nook.dmi'
	icon_state = "stool"
	item_chair = null
	resistance_flags = FLAMMABLE
	max_integrity = 40
	buildstacktype = /obj/item/stack/sheet/mineral/wood
	custom_materials = list(/datum/material/wood = SHEET_MATERIAL_AMOUNT)

/obj/structure/christmas_lake_rod_rack
	parent_type = /obj/structure/winter_equipment_rack
	name = "fishing rod rack"
	desc = "Free fishing rods, all lined up for the borrowing."
	icon = 'modular_aphelion/modules/christmas_planet/icons/fishing_nook.dmi'
	loan_type = /obj/item/fishing_rod
	limit_message = "you got one already!"

/obj/structure/christmas_lake_worm_bin
	name = "worm bin"
	desc = "A worm bin. How do they even survive out here?"
	icon = 'modular_aphelion/modules/christmas_planet/icons/fishing_nook.dmi'
	icon_state = "worms"
	anchored = TRUE
	density = TRUE

/obj/structure/christmas_lake_worm_bin/attack_hand(mob/living/user, list/modifiers)
	. = ..()
	if(. || !user.can_perform_action(src))
		return
	if(TIMER_COOLDOWN_RUNNING(user, type))
		balloon_alert(user, "wait a bit!")
		return TRUE
	TIMER_COOLDOWN_START(user, type, /obj/item/bait_can/worm::cooldown_time)
	user.put_in_hands(new /obj/item/food/bait/worm(drop_location()))
	return TRUE
