/obj/item/fish/candlefin_smelt
	name = "candlefin smelt"
	fish_id = "candlefin_smelt"
	desc = "I caught a candlefin smelt! Quick, make a fish!"
	icon = 'modular_aphelion/modules/christmas_planet/icons/fish.dmi'
	icon_state = "candlefin_smelt"
	dedicated_in_aquarium_icon = 'modular_aphelion/modules/christmas_planet/icons/fish.dmi'
	inhand_icon_state = "candlefin_smelt"
	lefthand_file = 'modular_aphelion/modules/christmas_planet/icons/fish_lefthand.dmi'
	righthand_file = 'modular_aphelion/modules/christmas_planet/icons/fish_righthand.dmi'
	sprite_width = 6
	sprite_height = 3
	random_case_rarity = FISH_RARITY_NOPE
	required_temperature_max = MIN_AQUARIUM_TEMP + 19
	stable_population = 8
	average_size = 18
	average_weight = 150
	beauty = FISH_BEAUTY_GOOD

/obj/item/fish/candlefin_smelt/Initialize(mapload, apply_qualities = TRUE)
	. = ..()
	add_traits(list(TRAIT_FISHING_BAIT, TRAIT_GOOD_QUALITY_BAIT), INNATE_TRAIT)

/obj/item/fish/aurora_trout
	name = "aurora trout"
	fish_id = "aurora_trout"
	desc = "I caught an aurora trout! I was beginning to have my trouts!"
	icon = 'modular_aphelion/modules/christmas_planet/icons/fish.dmi'
	icon_state = "aurora_trout"
	dedicated_in_aquarium_icon = 'modular_aphelion/modules/christmas_planet/icons/fish.dmi'
	inhand_icon_state = "aurora_trout"
	lefthand_file = 'modular_aphelion/modules/christmas_planet/icons/fish_lefthand.dmi'
	righthand_file = 'modular_aphelion/modules/christmas_planet/icons/fish_righthand.dmi'
	sprite_width = 9
	sprite_height = 5
	random_case_rarity = FISH_RARITY_NOPE
	required_temperature_max = MIN_AQUARIUM_TEMP + 19
	stable_population = 4
	average_size = 54
	average_weight = 1400
	beauty = FISH_BEAUTY_EXCELLENT
	favorite_bait = list(/obj/item/food/cranberries)
	fish_movement_type = /datum/fish_movement/accelerando

/obj/item/fish/yule_log
	name = "Yule Log"
	fish_id = "yule_log"
	desc = "I caught a Yule Log! You woodn't believe what it's been eating!"
	icon = 'modular_aphelion/modules/christmas_planet/icons/fish.dmi'
	icon_state = "yule_log"
	icon_state_dead = "yule_log_dead"
	dedicated_in_aquarium_icon = 'modular_aphelion/modules/christmas_planet/icons/fish.dmi'
	inhand_icon_state = "yule_log"
	lefthand_file = 'modular_aphelion/modules/christmas_planet/icons/fish_lefthand.dmi'
	righthand_file = 'modular_aphelion/modules/christmas_planet/icons/fish_righthand.dmi'
	sprite_width = 12
	sprite_height = 6
	random_case_rarity = FISH_RARITY_NOPE
	required_temperature_max = MIN_AQUARIUM_TEMP + 19
	stable_population = 2
	average_size = 165
	average_weight = 4000
	beauty = FISH_BEAUTY_GREAT
	favorite_bait = list(/obj/item/fish/candlefin_smelt)
	fish_movement_type = /datum/fish_movement/slow

/obj/item/fish/yule_log/update_size_and_weight(new_size = average_size, new_weight = average_weight, update_materials = TRUE)
	// Even the shortest log needs both hands. The parent appends "_wielded" on each size update.
	inhand_icon_state = initial(inhand_icon_state)
	return ..(max(new_size, FISH_SIZE_TWO_HANDS_REQUIRED + 1), new_weight, update_materials)
