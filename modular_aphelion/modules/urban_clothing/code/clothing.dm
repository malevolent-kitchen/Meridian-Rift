// See ../readme.md for the Crimson Grid and DarkPack credits.

/obj/item/clothing/under/urban_clothing
	abstract_type = /obj/item/clothing/under/urban_clothing
	icon = 'modular_aphelion/modules/urban_clothing/icons/item.dmi'
	worn_icon = 'modular_aphelion/modules/urban_clothing/icons/worn.dmi'
	inhand_icon_state = "bl_suit"
	can_adjust = FALSE
	female_sprite_flags = NO_FEMALE_UNIFORM
	supports_variations_flags = CLOTHING_DIGITIGRADE_MASK | CLOTHING_CERULEAN_MASK_LEGS | CLOTHING_BIG_LEGS_MASK
	bodyshapes_with_variations = BODYSHAPE_DIGITIGRADE | BODYSHAPE_CERULEAN

/obj/item/clothing/under/urban_clothing/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/urban_floor_sprite)

/obj/item/clothing/under/urban_clothing/baggy
	abstract_type = /obj/item/clothing/under/urban_clothing/baggy
	desc = "An oversized T-shirt layered over long sleeves and loose trousers."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_baggy
	greyscale_config_worn = /datum/greyscale_config/urban_baggy/worn
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_LEGS | CLOTHING_BIG_LEGS_MASK
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	greyscale_config_worn_digi = /datum/greyscale_config/urban_baggy/worn/digi
	greyscale_config_worn_vox = /datum/greyscale_config/urban_baggy/worn/vox
	greyscale_config_worn_better_vox = /datum/greyscale_config/urban_baggy/worn/primalis

/obj/item/clothing/under/urban_clothing/baggy/red
	name = "red baggy clothes"
	icon_state = "cg_jesse"
	post_init_icon_state = "cg_jesse"
	greyscale_colors = "#b0784c#e7d8bd#7e7c69"

/obj/item/clothing/under/urban_clothing/baggy/blue
	name = "blue baggy clothes"
	icon_state = "cg_jesse_blue"
	post_init_icon_state = "cg_jesse_blue"
	greyscale_colors = "#54778b#cac0ca#645959"

/obj/item/clothing/under/urban_clothing/baggy/white
	name = "white baggy clothes"
	icon_state = "cg_jesse_white"
	post_init_icon_state = "cg_jesse_white"
	greyscale_colors = "#e6dce5#4d4c4a#beb37d"

/obj/item/clothing/under/urban_clothing/baggy/brown
	name = "brown baggy clothes"
	icon_state = "cg_jesse_brown"
	post_init_icon_state = "cg_jesse_brown"
	greyscale_colors = "#bcb374#4d4c4a#4d5f6b"

/obj/item/clothing/under/urban_clothing/bootcut
	abstract_type = /obj/item/clothing/under/urban_clothing/bootcut
	desc = "A pair of belted jeans cut wide at the ankles to fit over boots."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	body_parts_covered = GROIN | LEGS
	greyscale_config = /datum/greyscale_config/urban_bootcut
	greyscale_config_worn = /datum/greyscale_config/urban_bootcut/worn
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_LEGS | CLOTHING_BIG_LEGS_MASK
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	greyscale_config_worn_digi = /datum/greyscale_config/urban_bootcut/worn/digi
	greyscale_config_worn_vox = /datum/greyscale_config/urban_bootcut/worn/vox
	greyscale_config_worn_better_vox = /datum/greyscale_config/urban_bootcut/worn/primalis

/obj/item/clothing/under/urban_clothing/bootcut/grey
	name = "grey bootcut jeans"
	icon_state = "cg_bootcut1"
	post_init_icon_state = "cg_bootcut1"
	greyscale_colors = "#616667#2d1d1a"

/obj/item/clothing/under/urban_clothing/bootcut/stonewashed
	name = "stonewashed bootcut jeans"
	icon_state = "cg_bootcut2"
	post_init_icon_state = "cg_bootcut2"
	greyscale_colors = "#8aa6a0#79472c"

/obj/item/clothing/under/urban_clothing/bootcut/blue
	name = "blue bootcut jeans"
	icon_state = "cg_bootcut3"
	post_init_icon_state = "cg_bootcut3"
	greyscale_colors = "#697b85#473429"

/obj/item/clothing/under/urban_clothing/tripp
	abstract_type = /obj/item/clothing/under/urban_clothing/tripp
	desc = "Wide-legged jeans with straps and metal fittings."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	body_parts_covered = GROIN | LEGS
	greyscale_config = /datum/greyscale_config/urban_tripp
	greyscale_config_worn = /datum/greyscale_config/urban_tripp/worn
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_LEGS | CLOTHING_BIG_LEGS_MASK
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	greyscale_config_worn_digi = /datum/greyscale_config/urban_tripp/worn/digi
	greyscale_config_worn_vox = /datum/greyscale_config/urban_tripp/worn/vox
	greyscale_config_worn_better_vox = /datum/greyscale_config/urban_tripp/worn/primalis

/obj/item/clothing/under/urban_clothing/tripp/grey
	name = "grey Tripp jeans"
	icon_state = "cg_tripp1"
	post_init_icon_state = "cg_tripp1"
	greyscale_colors = "#7b7b7b#b6b6b6"

/obj/item/clothing/under/urban_clothing/tripp/blue
	name = "blue Tripp jeans"
	icon_state = "cg_tripp2"
	post_init_icon_state = "cg_tripp2"
	greyscale_colors = "#697b85#b6b6b6"

/obj/item/clothing/under/urban_clothing/tripp/red
	name = "red Tripp jeans"
	icon_state = "cg_tripp3"
	post_init_icon_state = "cg_tripp3"
	greyscale_colors = "#827373#c32e2e"

/obj/item/clothing/under/urban_clothing/gown
	abstract_type = /obj/item/clothing/under/urban_clothing/gown
	desc = "A floor-length gown with a plunging neckline, gold fastenings and a high side slit."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_gown
	greyscale_config_worn = /datum/greyscale_config/urban_gown/worn
	body_parts_covered = CHEST | GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	greyscale_config_worn_digi = /datum/greyscale_config/urban_gown/worn/digi
	greyscale_config_worn_vox = /datum/greyscale_config/urban_gown/worn/vox
	greyscale_config_worn_better_vox = /datum/greyscale_config/urban_gown/worn/primalis

/obj/item/clothing/under/urban_clothing/gown/black
	name = "black evening gown"
	icon_state = "cg_gown_black"
	post_init_icon_state = "cg_gown_black"
	greyscale_colors = "#313435"

/obj/item/clothing/under/urban_clothing/gown/white
	name = "white evening gown"
	icon_state = "cg_gown_white"
	post_init_icon_state = "cg_gown_white"
	greyscale_colors = "#ffffff"

/obj/item/clothing/under/urban_clothing/tailored
	abstract_type = /obj/item/clothing/under/urban_clothing/tailored
	desc = "A formal jacket, shirt and tailored trousers."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_tailored
	greyscale_config_worn = /datum/greyscale_config/urban_tailored/worn
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_LEGS | CLOTHING_BIG_LEGS_MASK
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	greyscale_config_worn_digi = /datum/greyscale_config/urban_tailored/worn/digi
	greyscale_config_worn_vox = /datum/greyscale_config/urban_tailored/worn/vox
	greyscale_config_worn_better_vox = /datum/greyscale_config/urban_tailored/worn/primalis

/obj/item/clothing/under/urban_clothing/tailored/black
	name = "black tailored suit"
	icon_state = "cg_suit"
	post_init_icon_state = "cg_suit"
	greyscale_colors = "#444444"

/obj/item/clothing/under/urban_clothing/tailored/red
	name = "red tailored suit"
	icon_state = "cg_sheriff"
	post_init_icon_state = "cg_sheriff"
	greyscale_colors = "#753024"

/obj/item/clothing/under/urban_clothing/tailored/blue
	name = "blue tailored suit"
	icon_state = "cg_clerk"
	post_init_icon_state = "cg_clerk"
	greyscale_colors = "#39424c"

/obj/item/clothing/under/urban_clothing/tailored/brown
	name = "brown tailored suit"
	icon_state = "cg_archivist"
	post_init_icon_state = "cg_archivist"
	greyscale_colors = "#8e7556"

/obj/item/clothing/under/urban_clothing/tailored/princely
	name = "princely tailored suit"
	icon_state = "cg_prince"
	post_init_icon_state = "cg_prince"
	greyscale_colors = "#444444"

/obj/item/clothing/under/urban_clothing/tailored_skirt
	abstract_type = /obj/item/clothing/under/urban_clothing/tailored_skirt
	desc = "A formal jacket and shirt with a matching skirt."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_tailored_skirt
	greyscale_config_worn = /datum/greyscale_config/urban_tailored_skirt/worn
	body_parts_covered = CHEST | GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN | CLOTHING_BIG_LEGS_SKIRT_MASK
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	greyscale_config_worn_digi = /datum/greyscale_config/urban_tailored_skirt/worn/digi
	greyscale_config_worn_vox = /datum/greyscale_config/urban_tailored_skirt/worn/vox
	greyscale_config_worn_better_vox = /datum/greyscale_config/urban_tailored_skirt/worn/primalis

/obj/item/clothing/under/urban_clothing/tailored_skirt/black
	name = "black tailored skirt suit"
	icon_state = "cg_suit_f"
	post_init_icon_state = "cg_suit_f"
	greyscale_colors = "#444444"

/obj/item/clothing/under/urban_clothing/tailored_skirt/red
	name = "red tailored skirt suit"
	icon_state = "cg_sheriff_f"
	post_init_icon_state = "cg_sheriff_f"
	greyscale_colors = "#753024"

/obj/item/clothing/under/urban_clothing/tailored_skirt/blue
	name = "blue tailored skirt suit"
	icon_state = "cg_clerk_f"
	post_init_icon_state = "cg_clerk_f"
	greyscale_colors = "#39424c"

/obj/item/clothing/under/urban_clothing/tailored_skirt/brown
	name = "brown tailored skirt suit"
	icon_state = "cg_archivist_f"
	post_init_icon_state = "cg_archivist_f"
	greyscale_colors = "#8e7556"

/obj/item/clothing/under/urban_clothing/tailored_skirt/princely
	name = "princely tailored skirt suit"
	icon_state = "cg_prince_f"
	post_init_icon_state = "cg_prince_f"
	greyscale_colors = "#444444"

/obj/item/clothing/under/urban_clothing/luxury
	abstract_type = /obj/item/clothing/under/urban_clothing/luxury
	desc = "A formal suit with a contrasting dress shirt."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_luxury
	greyscale_config_worn = /datum/greyscale_config/urban_luxury/worn
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_LEGS | CLOTHING_BIG_LEGS_MASK
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	greyscale_config_worn_digi = /datum/greyscale_config/urban_luxury/worn/digi
	greyscale_config_worn_vox = /datum/greyscale_config/urban_luxury/worn/vox
	greyscale_config_worn_better_vox = /datum/greyscale_config/urban_luxury/worn/primalis

/obj/item/clothing/under/urban_clothing/luxury/red
	name = "red luxury suit"
	icon_state = "cg_fancy_gray"
	post_init_icon_state = "cg_fancy_gray"
	greyscale_colors = "#9c4c3c#bfc0b5"

/obj/item/clothing/under/urban_clothing/luxury/grey
	name = "grey luxury suit"
	icon_state = "cg_fancy_red"
	post_init_icon_state = "cg_fancy_red"
	greyscale_colors = "#eceff6#b4274a"

/obj/item/clothing/under/urban_clothing/rollneck
	abstract_type = /obj/item/clothing/under/urban_clothing/rollneck
	desc = "A soft turtleneck with belted trousers."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_rollneck
	greyscale_config_worn = /datum/greyscale_config/urban_rollneck/worn
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_LEGS | CLOTHING_BIG_LEGS_MASK
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	greyscale_config_worn_digi = /datum/greyscale_config/urban_rollneck/worn/digi
	greyscale_config_worn_vox = /datum/greyscale_config/urban_rollneck/worn/vox
	greyscale_config_worn_better_vox = /datum/greyscale_config/urban_rollneck/worn/primalis

/obj/item/clothing/under/urban_clothing/rollneck/navy
	name = "navy turtleneck outfit"
	icon_state = "cg_turtleneck_navy"
	post_init_icon_state = "cg_turtleneck_navy"
	greyscale_colors = "#363d49"

/obj/item/clothing/under/urban_clothing/rollneck/red
	name = "red turtleneck outfit"
	icon_state = "cg_turtleneck_red"
	post_init_icon_state = "cg_turtleneck_red"
	greyscale_colors = "#9c3631"

/obj/item/clothing/under/urban_clothing/rollneck/white
	name = "white turtleneck outfit"
	icon_state = "cg_turtleneck_white"
	post_init_icon_state = "cg_turtleneck_white"
	greyscale_colors = "#d1ccb6"

/obj/item/clothing/under/urban_clothing/tank
	abstract_type = /obj/item/clothing/under/urban_clothing/tank
	desc = "A sleeveless top and loose trousers."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_tank
	greyscale_config_worn = /datum/greyscale_config/urban_tank/worn
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_LEGS | CLOTHING_BIG_LEGS_MASK
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	greyscale_config_worn_digi = /datum/greyscale_config/urban_tank/worn/digi
	greyscale_config_worn_vox = /datum/greyscale_config/urban_tank/worn/vox
	greyscale_config_worn_better_vox = /datum/greyscale_config/urban_tank/worn/primalis

/obj/item/clothing/under/urban_clothing/tank/yellow
	name = "yellow tank top outfit"
	icon_state = "cg_larry"
	post_init_icon_state = "cg_larry"
	greyscale_colors = "#b2b153#40444a"

/obj/item/clothing/under/urban_clothing/tank/white
	name = "white tank top outfit"
	icon_state = "cg_bandit"
	post_init_icon_state = "cg_bandit"
	greyscale_colors = "#cab9a4#22262f"

/obj/item/clothing/under/urban_clothing/dress
	abstract_type = /obj/item/clothing/under/urban_clothing/dress
	desc = "A fitted dress with a low hem."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_dress
	greyscale_config_worn = /datum/greyscale_config/urban_dress/worn
	body_parts_covered = CHEST | GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	greyscale_config_worn_digi = /datum/greyscale_config/urban_dress/worn/digi
	greyscale_config_worn_vox = /datum/greyscale_config/urban_dress/worn/vox
	greyscale_config_worn_better_vox = /datum/greyscale_config/urban_dress/worn/primalis

/obj/item/clothing/under/urban_clothing/dress/black
	name = "black cocktail dress"
	icon_state = "cg_business"
	post_init_icon_state = "cg_business"
	greyscale_colors = "#4c4645"

/obj/item/clothing/under/urban_clothing/dress/red
	name = "red cocktail dress"
	icon_state = "cg_toreador_female"
	post_init_icon_state = "cg_toreador_female"
	greyscale_colors = "#a41f16"

/obj/item/clothing/under/urban_clothing/overalls
	abstract_type = /obj/item/clothing/under/urban_clothing/overalls
	desc = "A pair of heavy overalls with metal clasps."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_overalls
	greyscale_config_worn = /datum/greyscale_config/urban_overalls/worn
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_LEGS | CLOTHING_BIG_LEGS_MASK
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	greyscale_config_worn_digi = /datum/greyscale_config/urban_overalls/worn/digi
	greyscale_config_worn_vox = /datum/greyscale_config/urban_overalls/worn/vox
	greyscale_config_worn_better_vox = /datum/greyscale_config/urban_overalls/worn/primalis

/obj/item/clothing/under/urban_clothing/overalls/blue
	name = "blue work overalls"
	icon_state = "cg_mechanic"
	post_init_icon_state = "cg_mechanic"
	greyscale_colors = "#708090"

/obj/item/clothing/under/urban_clothing/overalls/black
	name = "black work overalls"
	icon_state = "cg_graveyard"
	post_init_icon_state = "cg_graveyard"
	greyscale_colors = "#444444"

/obj/item/clothing/under/urban_clothing/short_top
	abstract_type = /obj/item/clothing/under/urban_clothing/short_top
	desc = "A cropped top with casual trousers."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_short_top
	greyscale_config_worn = /datum/greyscale_config/urban_short_top/worn
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_LEGS | CLOTHING_BIG_LEGS_MASK
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	greyscale_config_worn_digi = /datum/greyscale_config/urban_short_top/worn/digi
	greyscale_config_worn_vox = /datum/greyscale_config/urban_short_top/worn/vox
	greyscale_config_worn_better_vox = /datum/greyscale_config/urban_short_top/worn/primalis

/obj/item/clothing/under/urban_clothing/short_top/red
	name = "red crop top outfit"
	icon_state = "cg_red"
	post_init_icon_state = "cg_red"
	greyscale_colors = "#90352e"

/obj/item/clothing/under/urban_clothing/short_top/black
	name = "black crop top outfit"
	icon_state = "cg_black"
	post_init_icon_state = "cg_black"
	greyscale_colors = "#444444"

/obj/item/clothing/under/urban_clothing/dress_shirt
	abstract_type = /obj/item/clothing/under/urban_clothing/dress_shirt
	desc = "A dress shirt with dark slacks."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_dress_shirt
	greyscale_config_worn = /datum/greyscale_config/urban_dress_shirt/worn
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_LEGS | CLOTHING_BIG_LEGS_MASK
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	greyscale_config_worn_digi = /datum/greyscale_config/urban_dress_shirt/worn/digi
	greyscale_config_worn_vox = /datum/greyscale_config/urban_dress_shirt/worn/vox
	greyscale_config_worn_better_vox = /datum/greyscale_config/urban_dress_shirt/worn/primalis

/obj/item/clothing/under/urban_clothing/dress_shirt/red
	name = "red button-down shirt outfit"
	icon_state = "cg_toreador_m"
	post_init_icon_state = "cg_toreador_m"
	greyscale_colors = "#881f1a#22262f"

/obj/item/clothing/under/urban_clothing/dress_shirt/grey
	name = "grey button-down shirt outfit"
	icon_state = "cg_brujah_m"
	post_init_icon_state = "cg_brujah_m"
	greyscale_colors = "#6b6861#454a47"

/obj/item/clothing/under/urban_clothing/bar
	abstract_type = /obj/item/clothing/under/urban_clothing/bar
	desc = "A formal shirt and waistcoat with contrasting evening wear."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	body_parts_covered = CHEST | GROIN
	greyscale_config = /datum/greyscale_config/urban_bar
	greyscale_config_worn = /datum/greyscale_config/urban_bar/worn
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_LEGS | CLOTHING_BIG_LEGS_MASK
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	greyscale_config_worn_digi = /datum/greyscale_config/urban_bar/worn/digi
	greyscale_config_worn_vox = /datum/greyscale_config/urban_bar/worn/vox
	greyscale_config_worn_better_vox = /datum/greyscale_config/urban_bar/worn/primalis
	greyscale_config_worn_teshari = /datum/greyscale_config/urban_bar/worn/teshari

/obj/item/clothing/under/urban_clothing/bar/trousers
	name = "bartender outfit with trousers"
	icon_state = "cg_bar"
	post_init_icon_state = "cg_bar"
	greyscale_colors = "#551e15#444444"

/obj/item/clothing/under/urban_clothing/bar/skirt
	name = "bartender outfit with skirt"
	icon_state = "cg_bar_f"
	post_init_icon_state = "cg_bar_f"
	greyscale_colors = "#551e15#444444"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN | CLOTHING_BIG_LEGS_SKIRT_MASK

/obj/item/clothing/under/urban_clothing/ranger
	name = "Ranger uniform"
	desc = "A black turtleneck and trousers like those worn by park rangers."
	icon_state = "cg_turtleneck_black"

/obj/item/clothing/under/urban_clothing/scruffy
	name = "scruffy suit"
	desc = "A creased business suit that could use a trip to the cleaners."
	icon_state = "cg_agent"

/obj/item/clothing/under/urban_clothing/pristine
	name = "pristine white suit"
	desc = "An immaculately pressed white suit."
	icon_state = "cg_toreador_male"

/obj/item/clothing/under/urban_clothing/white_pants
	name = "stark white pants"
	desc = "A pair of startlingly white trousers."
	icon_state = "cg_malkav_pants"
	body_parts_covered = GROIN | LEGS

/obj/item/clothing/under/urban_clothing/blue_shirt
	name = "blue dress shirt outfit"
	desc = "A blue dress shirt tucked into smart trousers."
	icon_state = "cg_bogatyr"

/obj/item/clothing/under/urban_clothing/purple_shirt
	name = "purple dress shirt outfit"
	desc = "A purple dress shirt and matching outfit."
	icon_state = "cg_sexy"

/obj/item/clothing/under/urban_clothing/fatigues
	name = "military fatigues"
	desc = "A set of surplus military fatigues."
	icon_state = "cg_milfatigues"

/obj/item/clothing/under/urban_clothing/dirty_shirt
	name = "dirty shirt and trousers"
	desc = "A stained shirt and a well-worn pair of trousers."
	icon_state = "cg_homeless_m"

/obj/item/clothing/under/urban_clothing/catsuit
	name = "fitted catsuit"
	desc = "A close-fitting, one-piece catsuit."
	icon_state = "cg_malkav_suit"

/obj/item/clothing/under/urban_clothing/dirty_clothes
	name = "dirty skirt outfit"
	desc = "A rumpled outfit with a worn skirt."
	icon_state = "cg_homeless_f"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_LEGS | CLOTHING_BIG_LEGS_MASK
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'

/obj/item/clothing/under/urban_clothing/windbreaker
	name = "windbreaker outfit"
	desc = "A blue windbreaker worn with casual trousers."
	icon_state = "cg_voivode"

/obj/item/clothing/under/urban_clothing/bubway
	name = "Bubway uniform"
	desc = "A sandwich shop uniform with the Bubway colours."
	icon_state = "cg_bubway"

/obj/item/clothing/under/urban_clothing/gummaguts
	name = "Gummaguts uniform"
	desc = "A fast food uniform in Gummaguts colours."
	icon_state = "cg_gummaguts"

/obj/item/clothing/under/urban_clothing/bacotell
	name = "Bacotell uniform"
	desc = "A fast food uniform in Bacotell colours."
	icon_state = "cg_bacotell"

/obj/item/clothing/under/urban_clothing/slacks
	name = "grey attire with slacks"
	desc = "A coordinated grey outfit with slacks."
	icon_state = "cg_salubri_m"

/obj/item/clothing/under/urban_clothing/skirt
	name = "grey attire with skirt"
	desc = "A coordinated grey outfit with a skirt."
	icon_state = "cg_salubri_f"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_LEGS | CLOTHING_BIG_LEGS_MASK
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'

/obj/item/clothing/under/urban_clothing/gothic
	name = "gothic getup"
	desc = "A dark outfit with gothic detailing."
	icon_state = "cg_gothic"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_LEGS | CLOTHING_BIG_LEGS_MASK
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'

/obj/item/clothing/under/urban_clothing/pentagram
	name = "pentagram outfit"
	desc = "A dark outfit bearing a pentagram."
	icon_state = "cg_baali_m"

/obj/item/clothing/under/urban_clothing/formal_black
	name = "black luxury suit"
	desc = "A dark, sharply cut suit."
	icon_state = "cg_ventrue_m"

/obj/item/clothing/under/urban_clothing/formal_dress
	name = "dark luxury dress"
	desc = "A fitted formal outfit with a long skirt."
	icon_state = "cg_ventrue_f"
	body_parts_covered = CHEST | GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'

/obj/item/clothing/under/urban_clothing/office
	name = "white office suit"
	desc = "A white business suit with a dress shirt."
	icon_state = "cg_office"

/obj/item/clothing/under/urban_clothing/pentagram_skirt
	name = "pentagram skirt outfit"
	desc = "A pentagram shirt and a dark skirt."
	icon_state = "cg_baali_f"
	body_parts_covered = CHEST | GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'

/obj/item/clothing/under/urban_clothing/leather_pants
	name = "fitted leather pants"
	desc = "A pair of fitted leather trousers."
	icon_state = "cg_leather_pants"
	body_parts_covered = GROIN | LEGS

/obj/item/clothing/under/urban_clothing/purple_crop
	name = "purple cropped shirt"
	desc = "A purple cropped shirt with matching trousers."
	icon_state = "cg_toreador_f"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_LEGS | CLOTHING_BIG_LEGS_MASK
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'

/obj/item/clothing/under/urban_clothing/white_crop
	name = "white cropped shirt"
	desc = "A cropped white shirt paired with dark trousers."
	icon_state = "cg_brujah_f"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_LEGS | CLOTHING_BIG_LEGS_MASK
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'

/obj/item/clothing/under/urban_clothing/straps
	name = "black leather strap outfit"
	desc = "A dark leather outfit with fitted straps."
	icon_state = "cg_nosferatu_m"

/obj/item/clothing/under/urban_clothing/straps_top
	name = "black leather strap top outfit"
	desc = "A strappy leather top with matching trousers."
	icon_state = "cg_nosferatu_f"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_LEGS | CLOTHING_BIG_LEGS_MASK
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'

/obj/item/clothing/under/urban_clothing/rugged_red
	name = "red rugged outfit"
	desc = "A weathered red outfit for the outdoors."
	icon_state = "cg_gangrel_m"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_LEGS | CLOTHING_BIG_LEGS_MASK
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'

/obj/item/clothing/under/urban_clothing/rugged_blue
	name = "blue rugged outfit"
	desc = "A weathered blue outfit for the outdoors."
	icon_state = "cg_gangrel_f"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_LEGS | CLOTHING_BIG_LEGS_MASK
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'

/obj/item/clothing/under/urban_clothing/grimy
	name = "grimy pants"
	desc = "A pair of thoroughly grimy trousers."
	icon_state = "cg_malkavian_m"
	body_parts_covered = GROIN | LEGS

/obj/item/clothing/under/urban_clothing/gothic_skirt
	name = "gothic school uniform"
	desc = "A dark school uniform with a pleated skirt."
	icon_state = "cg_malkavian_f"
	body_parts_covered = CHEST | GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN | CLOTHING_BIG_LEGS_SKIRT_MASK
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'

/obj/item/clothing/under/urban_clothing/burgundy
	name = "burgundy suit"
	desc = "A dark red suit with contrasting trousers."
	icon_state = "cg_tremere_m"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_LEGS | CLOTHING_BIG_LEGS_MASK
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'

/obj/item/clothing/under/urban_clothing/burgundy_skirt
	name = "burgundy skirt suit"
	desc = "A formal burgundy outfit with a skirt."
	icon_state = "cg_tremere_f"
	body_parts_covered = CHEST | GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'

/obj/item/clothing/under/urban_clothing/dark_shirt
	name = "black dress shirt outfit"
	desc = "A dark dress shirt and coordinated trousers."
	icon_state = "cg_emo"

/obj/item/clothing/under/urban_clothing/white_shirt
	name = "white dress shirt outfit"
	desc = "A crisp white shirt and trousers."
	icon_state = "cg_bouncer"

/obj/item/clothing/under/urban_clothing/brown_shirt
	name = "brown dress shirt outfit"
	desc = "A brown dress shirt with dark trousers."
	icon_state = "cg_biker"

/obj/item/clothing/under/urban_clothing/scene_pink
	name = "pink scene outfit"
	desc = "A vivid pink outfit with patterned details."
	icon_state = "cg_scenetop_pink"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_LEGS | CLOTHING_BIG_LEGS_MASK
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'

/obj/item/clothing/under/urban_clothing/scene_moody
	name = "moody scene outfit"
	desc = "A dark layered outfit with contrasting accessories."
	icon_state = "cg_scenetop_moody"
	body_parts_covered = CHEST | GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'

/obj/item/clothing/under/urban_clothing/scene_leopard
	name = "leopard-print scene outfit"
	desc = "A short outfit with leopard-print accents."
	icon_state = "cg_scenetop_leopard"
	body_parts_covered = CHEST | GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'

/obj/item/clothing/under/urban_clothing/scene_zim
	name = "Intruder Zim outfit"
	desc = "A patterned outfit with bright green accents."
	icon_state = "cg_scenetop_zim"
	body_parts_covered = CHEST | GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'

/obj/item/clothing/under/urban_clothing/burlesque
	name = "burlesque stage outfit"
	desc = "A theatrical costume for a cabaret performance."
	icon_state = "cg_burlesque"
	body_parts_covered = CHEST | GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'

/obj/item/clothing/under/urban_clothing/shorts
	name = "Daisy Dukes"
	desc = "A pair of cut-off denim shorts."
	icon_state = "cg_daisyd"
	body_parts_covered = GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'

/obj/item/clothing/under/urban_clothing/overcoat
	name = "black overcoat outfit"
	desc = "A dark overcoat worn over smart clothes."
	icon_state = "cg_rich"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_LEGS | CLOTHING_BIG_LEGS_MASK
	bodyshapes_with_variations = BODYSHAPE_CERULEAN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'

/obj/item/clothing/suit/toggle/urban_clothing
	abstract_type = /obj/item/clothing/suit/toggle/urban_clothing
	icon = 'modular_aphelion/modules/urban_clothing/icons/item.dmi'
	worn_icon = 'modular_aphelion/modules/urban_clothing/icons/worn.dmi'
	inhand_icon_state = "bl_suit"
	body_parts_covered = CHEST | GROIN | ARMS
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION_NO_NEW_ICON
	toggle_noun = "zip"

/obj/item/clothing/suit/toggle/urban_clothing/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/urban_floor_sprite)

/obj/item/clothing/suit/toggle/urban_clothing/bomber
	abstract_type = /obj/item/clothing/suit/toggle/urban_clothing/bomber
	desc = "A leather flight jacket with a thick fur collar."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_bomber
	greyscale_config_worn = /datum/greyscale_config/urban_bomber/worn

/obj/item/clothing/suit/toggle/urban_clothing/bomber/brown
	name = "brown bomber jacket"
	icon_state = "cg_fur1"
	post_init_icon_state = "cg_fur1"
	greyscale_colors = "#745f4e#e4d6b7"

/obj/item/clothing/suit/toggle/urban_clothing/bomber/tan
	name = "tan bomber jacket"
	icon_state = "cg_fur2"
	post_init_icon_state = "cg_fur2"
	greyscale_colors = "#b0a28e#5d4136"

/obj/item/clothing/suit/toggle/urban_clothing/bomber/black
	name = "black bomber jacket"
	icon_state = "cg_fur3"
	post_init_icon_state = "cg_fur3"
	greyscale_colors = "#5b5756#e4d6b7"

/obj/item/clothing/suit/toggle/urban_clothing/leather
	abstract_type = /obj/item/clothing/suit/toggle/urban_clothing/leather
	desc = "A leather jacket with a metal zip and a plain collar."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_leather
	greyscale_config_worn = /datum/greyscale_config/urban_leather/worn

/obj/item/clothing/suit/toggle/urban_clothing/leather/brown
	name = "brown plain leather jacket"
	icon_state = "cg_plain1"
	post_init_icon_state = "cg_plain1"
	greyscale_colors = "#745f4e"

/obj/item/clothing/suit/toggle/urban_clothing/leather/black
	name = "black plain leather jacket"
	icon_state = "cg_plain2"
	post_init_icon_state = "cg_plain2"
	greyscale_colors = "#5b5756"

/obj/item/clothing/suit/toggle/urban_clothing/leather/tan
	name = "tan plain leather jacket"
	icon_state = "cg_plain3"
	post_init_icon_state = "cg_plain3"
	greyscale_colors = "#9e907b"

/obj/item/clothing/suit/toggle/urban_clothing/field
	name = "military field jacket"
	desc = "A faded olive field jacket with roomy patch pockets."
	icon_state = "cg_m65"

/obj/item/clothing/suit/urban_clothing
	abstract_type = /obj/item/clothing/suit/urban_clothing
	icon = 'modular_aphelion/modules/urban_clothing/icons/item.dmi'
	worn_icon = 'modular_aphelion/modules/urban_clothing/icons/worn.dmi'
	inhand_icon_state = "bl_suit"
	body_parts_covered = CHEST | GROIN | ARMS
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION_NO_NEW_ICON

/obj/item/clothing/suit/urban_clothing/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/urban_floor_sprite)

/obj/item/clothing/suit/urban_clothing/racing
	abstract_type = /obj/item/clothing/suit/urban_clothing/racing
	desc = "A two-tone motorcycle jacket with sponsor patches. For show use only."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_racing
	greyscale_config_worn = /datum/greyscale_config/urban_racing/worn

/obj/item/clothing/suit/urban_clothing/racing/black_yellow
	name = "black and yellow racing jacket"
	icon_state = "cg_blackyellow_racejacket"
	post_init_icon_state = "cg_blackyellow_racejacket"
	greyscale_colors = "#444444#b6be40"

/obj/item/clothing/suit/urban_clothing/racing/black_blue
	name = "black and blue racing jacket"
	icon_state = "cg_blackblue_racejacket"
	post_init_icon_state = "cg_blackblue_racejacket"
	greyscale_colors = "#444444#4c638d"

/obj/item/clothing/suit/urban_clothing/racing/white_red
	name = "white and red racing jacket"
	icon_state = "cg_whitered_racejacket"
	post_init_icon_state = "cg_whitered_racejacket"
	greyscale_colors = "#a8c4c3#832133"

/obj/item/clothing/suit/urban_clothing/racing/white_yellow
	name = "white and yellow racing jacket"
	icon_state = "cg_whiteyellow_racejacket"
	post_init_icon_state = "cg_whiteyellow_racejacket"
	greyscale_colors = "#a8c4c3#b6be40"

/obj/item/clothing/suit/urban_clothing/racing/blue_white
	name = "blue and white racing jacket"
	icon_state = "cg_bluewhite_racejacket"
	post_init_icon_state = "cg_bluewhite_racejacket"
	greyscale_colors = "#4c638d#a8c4c3"

/obj/item/clothing/suit/urban_clothing/racing/red_white
	name = "red and white racing jacket"
	icon_state = "cg_redwhite_racejacket"
	post_init_icon_state = "cg_redwhite_racejacket"
	greyscale_colors = "#832133#a8c4c3"

/obj/item/clothing/suit/urban_clothing/shawl
	abstract_type = /obj/item/clothing/suit/urban_clothing/shawl
	desc = "A soft wrap draped loosely around the shoulders."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_shawl
	greyscale_config_worn = /datum/greyscale_config/urban_shawl/worn
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN
	greyscale_config_worn_digi = /datum/greyscale_config/urban_shawl/worn/digi
	greyscale_config_worn_vox = /datum/greyscale_config/urban_shawl/worn/vox
	greyscale_config_worn_better_vox = /datum/greyscale_config/urban_shawl/worn/primalis
	body_parts_covered = CHEST | ARMS

/obj/item/clothing/suit/urban_clothing/shawl/black
	name = "black shawl"
	icon_state = "cg_shawl_black"
	post_init_icon_state = "cg_shawl_black"
	greyscale_colors = "#313435"

/obj/item/clothing/suit/urban_clothing/shawl/white
	name = "white shawl"
	icon_state = "cg_shawl_white"
	post_init_icon_state = "cg_shawl_white"
	greyscale_colors = "#ffffff"

/obj/item/clothing/suit/urban_clothing/classic_bomber
	abstract_type = /obj/item/clothing/suit/urban_clothing/classic_bomber
	desc = "A short bomber jacket with a contrasting lining."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_classic_bomber
	greyscale_config_worn = /datum/greyscale_config/urban_classic_bomber/worn

/obj/item/clothing/suit/urban_clothing/classic_bomber/brown
	name = "brown classic bomber jacket"
	icon_state = "cg_bomber_classic"
	post_init_icon_state = "cg_bomber_classic"
	greyscale_colors = "#726045#ccbf91"

/obj/item/clothing/suit/urban_clothing/classic_bomber/grey
	name = "grey classic bomber jacket"
	icon_state = "cg_bomber_gray"
	post_init_icon_state = "cg_bomber_gray"
	greyscale_colors = "#4c4645#ccbf91"

/obj/item/clothing/suit/urban_clothing/street_coat
	abstract_type = /obj/item/clothing/suit/urban_clothing/street_coat
	desc = "A long coat with a wide collar."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_street_coat
	greyscale_config_worn = /datum/greyscale_config/urban_street_coat/worn
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN
	greyscale_config_worn_digi = /datum/greyscale_config/urban_street_coat/worn/digi
	greyscale_config_worn_vox = /datum/greyscale_config/urban_street_coat/worn/vox
	greyscale_config_worn_better_vox = /datum/greyscale_config/urban_street_coat/worn/primalis

/obj/item/clothing/suit/urban_clothing/street_coat/brown
	name = "brown street coat"
	icon_state = "cg_coat1"
	post_init_icon_state = "cg_coat1"
	greyscale_colors = "#99885a"

/obj/item/clothing/suit/urban_clothing/street_coat/green
	name = "green street coat"
	icon_state = "cg_coat2"
	post_init_icon_state = "cg_coat2"
	greyscale_colors = "#515e3e"

/obj/item/clothing/suit/urban_clothing/street_coat/black
	name = "black street coat"
	icon_state = "cg_winter1"
	post_init_icon_state = "cg_winter1"
	greyscale_colors = "#4c4645"

/obj/item/clothing/suit/urban_clothing/street_coat/red
	name = "red street coat"
	icon_state = "cg_winter2"
	post_init_icon_state = "cg_winter2"
	greyscale_colors = "#773024"

/obj/item/clothing/suit/urban_clothing/dress_jacket
	abstract_type = /obj/item/clothing/suit/urban_clothing/dress_jacket
	desc = "A neatly tailored jacket for formal occasions."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_dress_jacket
	greyscale_config_worn = /datum/greyscale_config/urban_dress_jacket/worn

/obj/item/clothing/suit/urban_clothing/dress_jacket/grey
	name = "grey dress jacket"
	icon_state = "cg_fancy_gray_jacket"
	post_init_icon_state = "cg_fancy_gray_jacket"
	greyscale_colors = "#bfc0b5"

/obj/item/clothing/suit/urban_clothing/dress_jacket/red
	name = "red dress jacket"
	icon_state = "cg_fancy_red_jacket"
	post_init_icon_state = "cg_fancy_red_jacket"
	greyscale_colors = "#b4274a"

/obj/item/clothing/suit/urban_clothing/biker
	abstract_type = /obj/item/clothing/suit/urban_clothing/biker
	desc = "A leather biker jacket with metal fastenings."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_biker
	greyscale_config_worn = /datum/greyscale_config/urban_biker/worn

/obj/item/clothing/suit/urban_clothing/biker/black
	name = "black biker jacket"
	icon_state = "cg_jacket1"
	post_init_icon_state = "cg_jacket1"
	greyscale_colors = "#444444"

/obj/item/clothing/suit/urban_clothing/biker/red
	name = "red biker jacket"
	icon_state = "cg_jacket3"
	post_init_icon_state = "cg_jacket3"
	greyscale_colors = "#6d0f0f"

/obj/item/clothing/suit/urban_clothing/cropped_biker
	abstract_type = /obj/item/clothing/suit/urban_clothing/cropped_biker
	desc = "A short leather jacket with metal fastenings."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_cropped_biker
	greyscale_config_worn = /datum/greyscale_config/urban_cropped_biker/worn

/obj/item/clothing/suit/urban_clothing/cropped_biker/black
	name = "black cropped biker jacket"
	icon_state = "cg_jacket1_cut"
	post_init_icon_state = "cg_jacket1_cut"
	greyscale_colors = "#444444"

/obj/item/clothing/suit/urban_clothing/cropped_biker/red
	name = "red cropped biker jacket"
	icon_state = "cg_jacket3_cut"
	post_init_icon_state = "cg_jacket3_cut"
	greyscale_colors = "#6d0f0f"

/obj/item/clothing/suit/urban_clothing/city_trench
	abstract_type = /obj/item/clothing/suit/urban_clothing/city_trench
	desc = "A long trench coat worn open at the front."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_city_trench
	greyscale_config_worn = /datum/greyscale_config/urban_city_trench/worn
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN
	greyscale_config_worn_digi = /datum/greyscale_config/urban_city_trench/worn/digi
	greyscale_config_worn_vox = /datum/greyscale_config/urban_city_trench/worn/vox
	greyscale_config_worn_better_vox = /datum/greyscale_config/urban_city_trench/worn/primalis
	body_parts_covered = CHEST | GROIN | LEGS | ARMS

/obj/item/clothing/suit/urban_clothing/city_trench/black
	name = "black city trench coat"
	icon_state = "cg_trench1"
	post_init_icon_state = "cg_trench1"
	greyscale_colors = "#4c4645"

/obj/item/clothing/suit/urban_clothing/city_trench/brown
	name = "brown city trench coat"
	icon_state = "cg_trench2"
	post_init_icon_state = "cg_trench2"
	greyscale_colors = "#726045"

/obj/item/clothing/suit/urban_clothing/city_trench/burgundy
	name = "burgundy city trench coat"
	icon_state = "cg_trench3"
	post_init_icon_state = "cg_trench3"
	greyscale_colors = "#551e15"

/obj/item/clothing/suit/urban_clothing/riot
	name = "replica police riot suit"
	desc = "A costume with foam plates sewn over a dark police uniform."
	icon_state = "cg_riot"
	body_parts_covered = CHEST | GROIN | ARMS | LEGS
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_LEGS | CLOTHING_BIG_LEGS_MASK
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'

// Vox need the fitted legs of this suit. The oversuit code selects the generic digitigrade sprite first.
/obj/item/clothing/suit/urban_clothing/riot/build_worn_icon(default_layer = 0, default_icon_file, isinhands = FALSE, female_uniform = NO_FEMALE_UNIFORM, override_state, override_file, bodyshape = NONE)
	var/mob/living/carbon/human/wearer = loc
	if(!isinhands && (bodyshape & BODYSHAPE_CUSTOM) && istype(wearer) && wearer.wear_suit == src && isvox(wearer))
		override_file = worn_icon_vox
	return ..(default_layer, default_icon_file, isinhands, female_uniform, override_state, override_file, bodyshape)

/obj/item/clothing/suit/urban_clothing/ranger
	name = "Ranger duty vest"
	desc = "A replica of the vest worn by park rangers. The pockets are sewn shut."
	icon_state = "cg_fbivest"
	body_parts_covered = CHEST
	inhand_icon_state = "armor"

/obj/item/clothing/suit/urban_clothing/trench
	name = "white trench coat"
	desc = "A long, white trench coat with wide lapels."
	icon_state = "cg_malkav_coat"
	body_parts_covered = CHEST | GROIN | ARMS | LEGS
	blood_overlay_type = "coat"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'

/obj/item/clothing/suit/urban_clothing/purple_fur
	name = "purple fur coat"
	desc = "A sweeping coat in deep purple and dark fur."
	icon_state = "cg_slickbackcoat"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'
	body_parts_covered = CHEST | GROIN | LEGS | ARMS

/obj/item/clothing/suit/urban_clothing/labcoat
	name = "vintage lab coat"
	desc = "An old-fashioned white laboratory coat."
	icon_state = "cg_labcoat"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'

/obj/item/clothing/suit/urban_clothing/leopard
	name = "leopard-print coat"
	desc = "A long coat patterned with leopard spots."
	icon_state = "cg_leopard_coat"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'

/obj/item/clothing/suit/urban_clothing/parka
	name = "military parka"
	desc = "A heavy parka in a desert night camouflage pattern."
	icon_state = "cg_desertnightparka"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'
	body_parts_covered = CHEST | GROIN | LEGS | ARMS

/obj/item/clothing/suit/urban_clothing/snakeskin
	name = "snakeskin jacket"
	desc = "A striking patterned jacket with wide lapels."
	icon_state = "cg_majima_jacket"

/obj/item/clothing/suit/urban_clothing/kasaya
	name = "kasaya"
	desc = "An ochre monastic robe worn over a dark inner layer."
	icon_state = "cg_kasaya"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'
	body_parts_covered = CHEST | GROIN | LEGS | ARMS
	flags_inv = HIDEJUMPSUIT

/obj/item/clothing/suit/urban_clothing/imam
	name = "imam's robe"
	desc = "A light robe with a contrasting trim."
	icon_state = "cg_imam"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'
	body_parts_covered = CHEST | GROIN | LEGS | ARMS
	flags_inv = HIDEJUMPSUIT

/obj/item/clothing/suit/urban_clothing/orthodox
	name = "Orthodox vestments"
	desc = "Ceremonial vestments with intricate gold detailing."
	icon_state = "cg_vestments"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'
	body_parts_covered = CHEST | GROIN | LEGS | ARMS
	flags_inv = HIDEJUMPSUIT

/obj/item/clothing/suit/urban_clothing/floral
	name = "navy Hawaiian overshirt"
	desc = "A navy beach shirt printed with pale flowers."
	icon_state = "cg_hawaiian_shirt"
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_colors = "#304a81#f1eedc"
	post_init_icon_state = "cg_hawaiian_shirt"
	greyscale_config = /datum/greyscale_config/urban_floral
	greyscale_config_worn = /datum/greyscale_config/urban_floral/worn

/obj/item/clothing/suit/hooded/styled/urban_clothing
	abstract_type = /obj/item/clothing/suit/hooded/styled/urban_clothing
	icon = 'modular_aphelion/modules/urban_clothing/icons/item.dmi'
	worn_icon = 'modular_aphelion/modules/urban_clothing/icons/worn.dmi'
	inhand_icon_state = "bl_suit"
	body_parts_covered = CHEST | GROIN | ARMS
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION_NO_NEW_ICON

/obj/item/clothing/suit/hooded/styled/urban_clothing/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/urban_floor_sprite)

/obj/item/clothing/suit/hooded/styled/urban_clothing/robe
	abstract_type = /obj/item/clothing/suit/hooded/styled/urban_clothing/robe
	desc = "A long flowing robe with a matching hood."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_robe
	greyscale_config_worn = /datum/greyscale_config/urban_robe/worn
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN
	greyscale_config_worn_digi = /datum/greyscale_config/urban_robe/worn/digi
	greyscale_config_worn_vox = /datum/greyscale_config/urban_robe/worn/vox
	greyscale_config_worn_better_vox = /datum/greyscale_config/urban_robe/worn/primalis
	body_parts_covered = CHEST | GROIN | LEGS | ARMS
	flags_inv = HIDEJUMPSUIT

/obj/item/clothing/suit/hooded/styled/urban_clothing/robe/white
	name = "white hooded robe"
	icon_state = "cg_robes"
	post_init_icon_state = "cg_robes"
	greyscale_colors = "#f4eeec"
	hoodtype = /obj/item/clothing/head/hooded/urban_clothing/robe/white

/obj/item/clothing/suit/hooded/styled/urban_clothing/robe/black
	name = "black hooded robe"
	icon_state = "cg_robes_black"
	post_init_icon_state = "cg_robes_black"
	greyscale_colors = "#525252"
	hoodtype = /obj/item/clothing/head/hooded/urban_clothing/robe/black

/obj/item/clothing/suit/hooded/styled/urban_clothing/robe/grey
	name = "grey hooded robe"
	icon_state = "cg_robes_grey"
	post_init_icon_state = "cg_robes_grey"
	greyscale_colors = "#8f8d8c"
	hoodtype = /obj/item/clothing/head/hooded/urban_clothing/robe/grey

/obj/item/clothing/suit/hooded/styled/urban_clothing/robe/darkred
	name = "dark red hooded robe"
	icon_state = "cg_robes_darkred"
	post_init_icon_state = "cg_robes_darkred"
	greyscale_colors = "#845f53"
	hoodtype = /obj/item/clothing/head/hooded/urban_clothing/robe/darkred

/obj/item/clothing/suit/hooded/styled/urban_clothing/robe/yellow
	name = "yellow hooded robe"
	icon_state = "cg_robes_yellow"
	post_init_icon_state = "cg_robes_yellow"
	greyscale_colors = "#b4b27c"
	hoodtype = /obj/item/clothing/head/hooded/urban_clothing/robe/yellow

/obj/item/clothing/suit/hooded/styled/urban_clothing/robe/green
	name = "green hooded robe"
	icon_state = "cg_robes_green"
	post_init_icon_state = "cg_robes_green"
	greyscale_colors = "#85886f"
	hoodtype = /obj/item/clothing/head/hooded/urban_clothing/robe/green

/obj/item/clothing/suit/hooded/styled/urban_clothing/robe/red
	name = "red hooded robe"
	icon_state = "cg_robes_red"
	post_init_icon_state = "cg_robes_red"
	greyscale_colors = "#b44736"
	hoodtype = /obj/item/clothing/head/hooded/urban_clothing/robe/red

/obj/item/clothing/suit/hooded/styled/urban_clothing/robe/purple
	name = "purple hooded robe"
	icon_state = "cg_robes_purple"
	post_init_icon_state = "cg_robes_purple"
	greyscale_colors = "#8f4685"
	hoodtype = /obj/item/clothing/head/hooded/urban_clothing/robe/purple

/obj/item/clothing/suit/hooded/styled/urban_clothing/robe/blue
	name = "blue hooded robe"
	icon_state = "cg_robes_blue"
	post_init_icon_state = "cg_robes_blue"
	greyscale_colors = "#3689b4"
	hoodtype = /obj/item/clothing/head/hooded/urban_clothing/robe/blue

/obj/item/clothing/suit/hooded/styled/urban_clothing/plain
	name = "pale pullover hoodie"
	desc = "A light-coloured sweatshirt with a drawstring hood."
	icon_state = "cg_hoodie"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'
	hoodtype = /obj/item/clothing/head/hooded/urban_clothing/hoodie

/obj/item/clothing/suit/hooded/styled/urban_clothing/zim
	name = "Intruder Zim hoodie"
	desc = "A patterned green hoodie with a matching hood."
	icon_state = "cg_hoodie_zim"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION | CLOTHING_CERULEAN_MASK_INBETWEEN
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'
	hoodtype = /obj/item/clothing/head/hooded/urban_clothing/hoodie_zim

/obj/item/clothing/neck/urban_clothing
	abstract_type = /obj/item/clothing/neck/urban_clothing
	icon = 'modular_aphelion/modules/urban_clothing/icons/item.dmi'
	worn_icon = 'modular_aphelion/modules/urban_clothing/icons/worn.dmi'
	inhand_icon_state = ""

/obj/item/clothing/neck/urban_clothing/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/urban_floor_sprite)

/obj/item/clothing/neck/urban_clothing/scarf
	abstract_type = /obj/item/clothing/neck/urban_clothing/scarf
	desc = "A thick scarf wrapped snugly around the neck."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_scarf
	greyscale_config_worn = /datum/greyscale_config/urban_scarf/worn

/obj/item/clothing/neck/urban_clothing/scarf/black
	name = "black winter scarf"
	icon_state = "cg_scarf"
	post_init_icon_state = "cg_scarf"
	greyscale_colors = "#302b2a"

/obj/item/clothing/neck/urban_clothing/scarf/white
	name = "white winter scarf"
	icon_state = "cg_scarf_white"
	post_init_icon_state = "cg_scarf_white"
	greyscale_colors = "#998f80"

/obj/item/clothing/neck/urban_clothing/scarf/red
	name = "red winter scarf"
	icon_state = "cg_scarf_red"
	post_init_icon_state = "cg_scarf_red"
	greyscale_colors = "#74271e"

/obj/item/clothing/neck/urban_clothing/scarf/blue
	name = "blue winter scarf"
	icon_state = "cg_scarf_blue"
	post_init_icon_state = "cg_scarf_blue"
	greyscale_colors = "#3a4449"

/obj/item/clothing/neck/urban_clothing/scarf/green
	name = "green winter scarf"
	icon_state = "cg_scarf_green"
	post_init_icon_state = "cg_scarf_green"
	greyscale_colors = "#293e22"

/obj/item/clothing/neck/urban_clothing/beads
	name = "wooden prayer beads"
	desc = "A string of polished wooden prayer beads."
	icon_state = "cg_beads"

/obj/item/clothing/shoes/urban_clothing
	abstract_type = /obj/item/clothing/shoes/urban_clothing
	icon = 'modular_aphelion/modules/urban_clothing/icons/item.dmi'
	worn_icon = 'modular_aphelion/modules/urban_clothing/icons/worn.dmi'
	inhand_icon_state = "jackboots"
	armor_type = /datum/armor/none
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION

/obj/item/clothing/shoes/urban_clothing/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/urban_floor_sprite)

/obj/item/clothing/shoes/urban_clothing/harness
	abstract_type = /obj/item/clothing/shoes/urban_clothing/harness
	desc = "Leather boots with buckled harnesses around the ankles."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config_worn_digi = /datum/greyscale_config/boots/worn/digi
	greyscale_config_worn_vox = /datum/greyscale_config/boots/worn/oldvox
	greyscale_config_worn_better_vox = /datum/greyscale_config/boots/worn/newvox
	greyscale_config_worn_teshari = /datum/greyscale_config/boots/worn/teshari

/obj/item/clothing/shoes/urban_clothing/harness/black
	name = "black harness boots"
	icon_state = "cg_harness1"
	post_init_icon_state = "boots"
	greyscale_colors = "#74706f"
	greyscale_config = /datum/greyscale_config/urban_harness_black
	greyscale_config_worn = /datum/greyscale_config/urban_harness_black/worn

/obj/item/clothing/shoes/urban_clothing/harness/brown
	name = "brown harness boots"
	icon_state = "cg_harness2"
	post_init_icon_state = "boots"
	greyscale_colors = "#877364"
	greyscale_config = /datum/greyscale_config/urban_harness_brown
	greyscale_config_worn = /datum/greyscale_config/urban_harness_brown/worn

/obj/item/clothing/shoes/urban_clothing/casual
	abstract_type = /obj/item/clothing/shoes/urban_clothing/casual
	desc = "Simple low shoes with a rounded toe."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_casual
	greyscale_config_worn = /datum/greyscale_config/urban_casual/worn
	greyscale_config_worn_digi = /datum/greyscale_config/urban_casual/worn/digi
	greyscale_config_worn_vox = /datum/greyscale_config/urban_casual/worn/vox
	greyscale_config_worn_better_vox = /datum/greyscale_config/urban_casual/worn/primalis
	greyscale_config_worn_teshari = /datum/greyscale_config/urban_casual/worn/teshari

/obj/item/clothing/shoes/urban_clothing/casual/black
	name = "black casual shoes"
	icon_state = "cg_shoes"
	post_init_icon_state = "cg_shoes"
	greyscale_colors = "#575757"

/obj/item/clothing/shoes/urban_clothing/casual/brown
	name = "brown casual shoes"
	icon_state = "cg_shoes_brown"
	post_init_icon_state = "cg_shoes_brown"
	greyscale_colors = "#4d3e33"

/obj/item/clothing/shoes/urban_clothing/casual/white
	name = "white casual shoes"
	icon_state = "cg_shoes_white"
	post_init_icon_state = "cg_shoes_white"
	greyscale_colors = "#fff1db"

/obj/item/clothing/shoes/urban_clothing/trainer
	abstract_type = /obj/item/clothing/shoes/urban_clothing/trainer
	desc = "Low-top trainers with rubber soles."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_trainer
	greyscale_config_worn = /datum/greyscale_config/urban_trainer/worn
	greyscale_config_worn_digi = /datum/greyscale_config/urban_trainer/worn/digi
	greyscale_config_worn_vox = /datum/greyscale_config/urban_trainer/worn/vox
	greyscale_config_worn_better_vox = /datum/greyscale_config/urban_trainer/worn/primalis
	greyscale_config_worn_teshari = /datum/greyscale_config/urban_trainer/worn/teshari

/obj/item/clothing/shoes/urban_clothing/trainer/white
	name = "white low-top sneakers"
	icon_state = "cg_sneakers"
	post_init_icon_state = "cg_sneakers"
	greyscale_colors = "#d8d8d8"

/obj/item/clothing/shoes/urban_clothing/trainer/red
	name = "red low-top sneakers"
	icon_state = "cg_sneakers_red"
	post_init_icon_state = "cg_sneakers_red"
	greyscale_colors = "#a55d51"

/obj/item/clothing/shoes/urban_clothing/heel
	abstract_type = /obj/item/clothing/shoes/urban_clothing/heel
	desc = "A pair of elegant high-heeled shoes."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_heel
	greyscale_config_worn = /datum/greyscale_config/urban_heel/worn
	greyscale_config_worn_digi = /datum/greyscale_config/urban_heel/worn/digi
	greyscale_config_worn_vox = /datum/greyscale_config/urban_heel/worn/vox
	greyscale_config_worn_better_vox = /datum/greyscale_config/urban_heel/worn/primalis
	greyscale_config_worn_teshari = /datum/greyscale_config/urban_heel/worn/teshari

/obj/item/clothing/shoes/urban_clothing/heel/black
	name = "black dress heels"
	icon_state = "cg_heels"
	post_init_icon_state = "cg_heels"
	greyscale_colors = "#575757"

/obj/item/clothing/shoes/urban_clothing/heel/red
	name = "red dress heels"
	icon_state = "cg_heels_red"
	post_init_icon_state = "cg_heels_red"
	greyscale_colors = "#a55d51"

/obj/item/clothing/shoes/urban_clothing/fur_boot
	abstract_type = /obj/item/clothing/shoes/urban_clothing/fur_boot
	desc = "A pair of tall boots trimmed with fur."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_fur_boot
	greyscale_config_worn = /datum/greyscale_config/urban_fur_boot/worn
	greyscale_config_worn_digi = /datum/greyscale_config/urban_fur_boot/worn/digi
	greyscale_config_worn_vox = /datum/greyscale_config/urban_fur_boot/worn/vox
	greyscale_config_worn_better_vox = /datum/greyscale_config/urban_fur_boot/worn/primalis
	greyscale_config_worn_teshari = /datum/greyscale_config/urban_fur_boot/worn/teshari

/obj/item/clothing/shoes/urban_clothing/fur_boot/black
	name = "black fur boots"
	icon_state = "cg_furboots_black"
	post_init_icon_state = "cg_furboots_black"
	greyscale_colors = "#575757"

/obj/item/clothing/shoes/urban_clothing/fur_boot/brown
	name = "brown fur boots"
	icon_state = "cg_furboots_brown"
	post_init_icon_state = "cg_furboots_brown"
	greyscale_colors = "#806e4b"

/obj/item/clothing/shoes/urban_clothing/laceup
	abstract_type = /obj/item/clothing/shoes/urban_clothing/laceup
	desc = "A sturdy-looking pair of lace-up boots."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_laceup
	greyscale_config_worn = /datum/greyscale_config/urban_laceup/worn
	greyscale_config_worn_digi = /datum/greyscale_config/urban_laceup/worn/digi
	greyscale_config_worn_vox = /datum/greyscale_config/urban_laceup/worn/vox
	greyscale_config_worn_better_vox = /datum/greyscale_config/urban_laceup/worn/primalis
	greyscale_config_worn_teshari = /datum/greyscale_config/urban_laceup/worn/teshari

/obj/item/clothing/shoes/urban_clothing/laceup/black
	name = "black lace-up boots"
	icon_state = "cg_jackboots"
	post_init_icon_state = "cg_jackboots"
	greyscale_colors = "#575757"

/obj/item/clothing/shoes/urban_clothing/laceup/punk
	name = "punk boots"
	icon_state = "cg_daboots"
	post_init_icon_state = "cg_daboots"
	greyscale_colors = "#575757"

/obj/item/clothing/shoes/urban_clothing/laceup/work
	name = "work boots"
	icon_state = "cg_jackboots_work"
	post_init_icon_state = "cg_jackboots_work"
	greyscale_colors = "#806e4b"

/obj/item/clothing/shoes/urban_clothing/high
	name = "high leather boots"
	desc = "Tall black boots that reach up the calf."
	icon_state = "cg_tall_boots"
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'
	worn_icon_teshari = 'modular_aphelion/modules/urban_clothing/icons/teshari.dmi'

/obj/item/clothing/shoes/urban_clothing/scales
	name = "scaled shoes"
	desc = "Pale shoes with a pattern of overlapping scales."
	icon_state = "cg_scales_shoes"
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'
	worn_icon_teshari = 'modular_aphelion/modules/urban_clothing/icons/teshari.dmi'

/obj/item/clothing/shoes/urban_clothing/business
	name = "polished business shoes"
	desc = "A pair of polished black dress shoes."
	icon_state = "cg_business_shoes"
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'
	worn_icon_teshari = 'modular_aphelion/modules/urban_clothing/icons/teshari.dmi'

/obj/item/clothing/shoes/urban_clothing/metal
	name = "metal-tipped shoes"
	desc = "Dress shoes with decorative metal toe caps."
	icon_state = "cg_metal_shoes"
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'
	worn_icon_teshari = 'modular_aphelion/modules/urban_clothing/icons/teshari.dmi'

/obj/item/clothing/shoes/urban_clothing/high_tops
	name = "knee-high sneakers"
	desc = "A pair of exceptionally tall sneakers."
	icon_state = "cg_pumped_up_kicks"
	worn_icon_digi = 'modular_aphelion/modules/urban_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/urban_clothing/icons/vox.dmi'
	worn_icon_better_vox = 'modular_aphelion/modules/urban_clothing/icons/primalis.dmi'
	worn_icon_teshari = 'modular_aphelion/modules/urban_clothing/icons/teshari.dmi'

/obj/item/clothing/gloves/urban_clothing
	abstract_type = /obj/item/clothing/gloves/urban_clothing
	icon = 'modular_aphelion/modules/urban_clothing/icons/item.dmi'
	worn_icon = 'modular_aphelion/modules/urban_clothing/icons/worn.dmi'

/obj/item/clothing/gloves/urban_clothing/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/urban_floor_sprite)

/obj/item/clothing/gloves/urban_clothing/formal
	abstract_type = /obj/item/clothing/gloves/urban_clothing/formal
	desc = "A pair of smooth dress gloves."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config_worn_vox = /datum/greyscale_config/vox_hands
	greyscale_config_worn_better_vox = /datum/greyscale_config/vox_hands/primalis

/obj/item/clothing/gloves/urban_clothing/formal/white
	name = "white opera gloves"
	icon_state = "cg_operagloves_white"
	post_init_icon_state = "gloves_worn"
	greyscale_colors = "#ffffff"
	greyscale_config = /datum/greyscale_config/urban_formal_white
	greyscale_config_worn = /datum/greyscale_config/urban_formal_white/worn

/obj/item/clothing/gloves/urban_clothing/formal/black
	name = "black opera gloves"
	icon_state = "cg_operagloves_black"
	post_init_icon_state = "gloves_worn"
	greyscale_colors = "#4b4e4e"
	greyscale_config = /datum/greyscale_config/urban_formal_black
	greyscale_config_worn = /datum/greyscale_config/urban_formal_black/worn

/obj/item/clothing/gloves/urban_clothing/formal/satin
	name = "satin gloves"
	icon_state = "cg_satin"
	post_init_icon_state = "gloves_worn"
	greyscale_colors = "#e6dce5"
	greyscale_config = /datum/greyscale_config/urban_formal_satin
	greyscale_config_worn = /datum/greyscale_config/urban_formal_satin/worn

/obj/item/clothing/gloves/urban_clothing/utility
	abstract_type = /obj/item/clothing/gloves/urban_clothing/utility
	desc = "A pair of costume gloves for everyday wear."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config_worn_vox = /datum/greyscale_config/vox_hands
	greyscale_config_worn_better_vox = /datum/greyscale_config/vox_hands/primalis

/obj/item/clothing/gloves/urban_clothing/utility/leather
	name = "leather gloves"
	icon_state = "cg_leather"
	post_init_icon_state = "gloves_worn"
	greyscale_colors = "#5b3c2d"
	greyscale_config = /datum/greyscale_config/urban_utility_leather
	greyscale_config_worn = /datum/greyscale_config/urban_utility_leather/worn

/obj/item/clothing/gloves/urban_clothing/utility/work
	name = "work gloves"
	icon_state = "cg_work"
	post_init_icon_state = "gloves_worn"
	greyscale_colors = "#4c4645"
	greyscale_config = /datum/greyscale_config/urban_utility_work
	greyscale_config_worn = /datum/greyscale_config/urban_utility_work/worn

/obj/item/clothing/gloves/urban_clothing/utility/cleaning
	name = "cleaning gloves"
	icon_state = "cg_cleaning"
	post_init_icon_state = "gloves_worn"
	greyscale_colors = "#dbe35e"
	greyscale_config = /datum/greyscale_config/urban_utility_cleaning
	greyscale_config_worn = /datum/greyscale_config/urban_utility_cleaning/worn

/obj/item/clothing/gloves/urban_clothing/utility/latex
	name = "latex gloves"
	icon_state = "cg_latex"
	post_init_icon_state = "gloves_worn"
	greyscale_colors = "#c4baa8"
	greyscale_config = /datum/greyscale_config/urban_utility_latex
	greyscale_config_worn = /datum/greyscale_config/urban_utility_latex/worn

/obj/item/clothing/gloves/urban_clothing/wristwatch
	name = "wristwatch"
	desc = "A small wristwatch with a decorative dial."
	icon_state = "cg_watch"
	gender = NEUTER
	article = null
	body_parts_covered = NONE
	siemens_coefficient = 1
	clothing_traits = list(TRAIT_FINGERPRINT_PASSTHROUGH)
	inhand_icon_state = ""
	greyscale_config_inhand_left = null
	greyscale_config_inhand_right = null

/obj/item/clothing/head/urban_clothing
	abstract_type = /obj/item/clothing/head/urban_clothing
	icon = 'modular_aphelion/modules/urban_clothing/icons/item.dmi'
	worn_icon = 'modular_aphelion/modules/urban_clothing/icons/worn.dmi'

/obj/item/clothing/head/urban_clothing/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/urban_floor_sprite)

/obj/item/clothing/head/urban_clothing/bike
	abstract_type = /obj/item/clothing/head/urban_clothing/bike
	desc = "A replica motorcycle helmet with a tinted visor. It offers no impact protection."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	inhand_icon_state = "helmet"
	flags_inv = HIDEMASK | HIDEEARS | HIDEEYES | HIDEHAIR | HIDEFACE | HIDEFACIALHAIR | HIDESNOUT
	greyscale_config = /datum/greyscale_config/urban_bike
	greyscale_config_worn = /datum/greyscale_config/urban_bike/worn

/obj/item/clothing/head/urban_clothing/bike/black
	name = "black bike helmet"
	icon_state = "cg_black_bikehelmet"
	post_init_icon_state = "cg_black_bikehelmet"
	greyscale_colors = "#424242"

/obj/item/clothing/head/urban_clothing/bike/white
	name = "white bike helmet"
	icon_state = "cg_white_bikehelmet"
	post_init_icon_state = "cg_white_bikehelmet"
	greyscale_colors = "#a8c4c3"

/obj/item/clothing/head/urban_clothing/bike/yellow
	name = "yellow bike helmet"
	icon_state = "cg_yellow_bikehelmet"
	post_init_icon_state = "cg_yellow_bikehelmet"
	greyscale_colors = "#b6be40"

/obj/item/clothing/head/urban_clothing/bike/red
	name = "red bike helmet"
	icon_state = "cg_red_bikehelmet"
	post_init_icon_state = "cg_red_bikehelmet"
	greyscale_colors = "#832133"

/obj/item/clothing/head/urban_clothing/bike/blue
	name = "blue bike helmet"
	icon_state = "cg_blue_bikehelmet"
	post_init_icon_state = "cg_blue_bikehelmet"
	greyscale_colors = "#4c638d"

/obj/item/clothing/head/urban_clothing/race
	abstract_type = /obj/item/clothing/head/urban_clothing/race
	desc = "A lightweight replica of a racing helmet, complete with painted stripes."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	inhand_icon_state = "helmet"
	flags_inv = HIDEMASK | HIDEEARS | HIDEEYES | HIDEHAIR | HIDEFACE | HIDEFACIALHAIR | HIDESNOUT
	greyscale_config = /datum/greyscale_config/urban_race
	greyscale_config_worn = /datum/greyscale_config/urban_race/worn

/obj/item/clothing/head/urban_clothing/race/blue
	name = "blue racing helmet"
	icon_state = "cg_blue_racehelmet"
	post_init_icon_state = "cg_blue_racehelmet"
	greyscale_colors = "#4c638d#b6be40"

/obj/item/clothing/head/urban_clothing/race/white
	name = "white racing helmet"
	icon_state = "cg_white_racehelmet"
	post_init_icon_state = "cg_white_racehelmet"
	greyscale_colors = "#a8c4c3#4c638d"

/obj/item/clothing/head/urban_clothing/fedora
	abstract_type = /obj/item/clothing/head/urban_clothing/fedora
	desc = "A soft felt fedora with a contrasting hatband."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	inhand_icon_state = "fedora"
	hair_mask = /datum/hair_mask/standard_hat_low
	greyscale_config = /datum/greyscale_config/urban_fedora
	greyscale_config_worn = /datum/greyscale_config/urban_fedora/worn

/obj/item/clothing/head/urban_clothing/fedora/grey
	name = "grey fedora"
	icon_state = "cg_fedora_grey"
	post_init_icon_state = "cg_fedora_grey"
	greyscale_colors = "#696d70#8a8478"

/obj/item/clothing/head/urban_clothing/fedora/tan
	name = "tan fedora"
	icon_state = "cg_fedora_tan"
	post_init_icon_state = "cg_fedora_tan"
	greyscale_colors = "#898474#1f2127"

/obj/item/clothing/head/urban_clothing/fedora/sage
	name = "sage fedora"
	icon_state = "cg_fedora_sage"
	post_init_icon_state = "cg_fedora_sage"
	greyscale_colors = "#a6a094#533730"

/obj/item/clothing/head/urban_clothing/flatcap
	abstract_type = /obj/item/clothing/head/urban_clothing/flatcap
	desc = "A rounded cloth cap with a short, stiff brim."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	inhand_icon_state = "fedora"
	hair_mask = /datum/hair_mask/standard_hat_low
	greyscale_config = /datum/greyscale_config/urban_flatcap
	greyscale_config_worn = /datum/greyscale_config/urban_flatcap/worn

/obj/item/clothing/head/urban_clothing/flatcap/grey
	name = "grey flat cap"
	icon_state = "cg_flatcap_grey"
	post_init_icon_state = "cg_flatcap_grey"
	greyscale_colors = "#696d70"

/obj/item/clothing/head/urban_clothing/flatcap/tan
	name = "tan flat cap"
	icon_state = "cg_flatcap_tan"
	post_init_icon_state = "cg_flatcap_tan"
	greyscale_colors = "#898474"

/obj/item/clothing/head/urban_clothing/flatcap/sage
	name = "sage flat cap"
	icon_state = "cg_flatcap_sage"
	post_init_icon_state = "cg_flatcap_sage"
	greyscale_colors = "#a6a094"

/obj/item/clothing/head/urban_clothing/baseball
	abstract_type = /obj/item/clothing/head/urban_clothing/baseball
	desc = "A two-tone cap with a curved bill."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	inhand_icon_state = "greyscale_softcap"
	hair_mask = /datum/hair_mask/standard_hat_low
	greyscale_config = /datum/greyscale_config/urban_baseball
	greyscale_config_worn = /datum/greyscale_config/urban_baseball/worn

/obj/item/clothing/head/urban_clothing/baseball/red
	name = "red baseball cap"
	icon_state = "cg_baseball_red"
	post_init_icon_state = "cg_baseball_red"
	greyscale_colors = "#d58d76#d9dcdc"

/obj/item/clothing/head/urban_clothing/baseball/blue
	name = "blue baseball cap"
	icon_state = "cg_baseball_blue"
	post_init_icon_state = "cg_baseball_blue"
	greyscale_colors = "#6d959b#d9dcdc"

/obj/item/clothing/head/urban_clothing/baseball/green
	name = "green baseball cap"
	icon_state = "cg_baseball_green"
	post_init_icon_state = "cg_baseball_green"
	greyscale_colors = "#91a385#d9dcdc"

/obj/item/clothing/head/urban_clothing/head_wrap
	abstract_type = /obj/item/clothing/head/urban_clothing/head_wrap
	desc = "A folded kerchief tied around the head."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	inhand_icon_state = "fedora"
	hair_mask = /datum/hair_mask/standard_hat_low
	greyscale_config = /datum/greyscale_config/urban_head_wrap
	greyscale_config_worn = /datum/greyscale_config/urban_head_wrap/worn

/obj/item/clothing/head/urban_clothing/head_wrap/brown
	name = "brown tied bandana"
	icon_state = "cg_bandana"
	post_init_icon_state = "cg_bandana"
	greyscale_colors = "#634532"

/obj/item/clothing/head/urban_clothing/head_wrap/red
	name = "red tied bandana"
	icon_state = "cg_bandana_red"
	post_init_icon_state = "cg_bandana_red"
	greyscale_colors = "#74271e"

/obj/item/clothing/head/urban_clothing/head_wrap/black
	name = "black tied bandana"
	icon_state = "cg_bandana_black"
	post_init_icon_state = "cg_bandana_black"
	greyscale_colors = "#625e5b"

/obj/item/clothing/head/urban_clothing/knit
	abstract_type = /obj/item/clothing/head/urban_clothing/knit
	desc = "A soft knit cap with a turned-up brim."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	inhand_icon_state = "fedora"
	hair_mask = /datum/hair_mask/standard_hat_low
	greyscale_config = /datum/greyscale_config/urban_knit
	greyscale_config_worn = /datum/greyscale_config/urban_knit/worn

/obj/item/clothing/head/urban_clothing/knit/red
	name = "red knit beanie"
	icon_state = "cg_hat"
	post_init_icon_state = "cg_hat"
	greyscale_colors = "#653838"

/obj/item/clothing/head/urban_clothing/knit/black
	name = "black knit beanie"
	icon_state = "cg_hat_black"
	post_init_icon_state = "cg_hat_black"
	greyscale_colors = "#302b2a"

/obj/item/clothing/head/urban_clothing/knit/worn
	name = "ragged beanie"
	icon_state = "cg_hat_homeless"
	post_init_icon_state = "cg_hat_homeless"
	greyscale_colors = "#4a2a22"

/obj/item/clothing/head/urban_clothing/wizard
	abstract_type = /obj/item/clothing/head/urban_clothing/wizard
	desc = "A tall, crooked hat with a broad brim. No magic required."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	inhand_icon_state = "wizhat"
	hair_mask = /datum/hair_mask/standard_hat_low
	greyscale_config = /datum/greyscale_config/urban_wizard
	greyscale_config_worn = /datum/greyscale_config/urban_wizard/worn

/obj/item/clothing/head/urban_clothing/wizard/blue
	name = "blue pointed wizard hat"
	icon_state = "cg_wizardhat_blue"
	post_init_icon_state = "cg_wizardhat_blue"
	greyscale_colors = "#3689b4"

/obj/item/clothing/head/urban_clothing/wizard/black
	name = "black pointed wizard hat"
	icon_state = "cg_wizardhat_black"
	post_init_icon_state = "cg_wizardhat_black"
	greyscale_colors = "#525252"

/obj/item/clothing/head/urban_clothing/wizard/darkred
	name = "dark red pointed wizard hat"
	icon_state = "cg_wizardhat_darkred"
	post_init_icon_state = "cg_wizardhat_darkred"
	greyscale_colors = "#845f53"

/obj/item/clothing/head/urban_clothing/wizard/green
	name = "green pointed wizard hat"
	icon_state = "cg_wizardhat_green"
	post_init_icon_state = "cg_wizardhat_green"
	greyscale_colors = "#85886f"

/obj/item/clothing/head/urban_clothing/wizard/grey
	name = "grey pointed wizard hat"
	icon_state = "cg_wizardhat_grey"
	post_init_icon_state = "cg_wizardhat_grey"
	greyscale_colors = "#8f8d8c"

/obj/item/clothing/head/urban_clothing/wizard/purple
	name = "purple pointed wizard hat"
	icon_state = "cg_wizardhat_purple"
	post_init_icon_state = "cg_wizardhat_purple"
	greyscale_colors = "#8f4685"

/obj/item/clothing/head/urban_clothing/wizard/red
	name = "red pointed wizard hat"
	icon_state = "cg_wizardhat_red"
	post_init_icon_state = "cg_wizardhat_red"
	greyscale_colors = "#b44736"

/obj/item/clothing/head/urban_clothing/wizard/white
	name = "white pointed wizard hat"
	icon_state = "cg_wizardhat_white"
	post_init_icon_state = "cg_wizardhat_white"
	greyscale_colors = "#f4eeec"

/obj/item/clothing/head/urban_clothing/wizard/yellow
	name = "yellow pointed wizard hat"
	icon_state = "cg_wizardhat_yellow"
	post_init_icon_state = "cg_wizardhat_yellow"
	greyscale_colors = "#b4b27c"

/obj/item/clothing/head/urban_clothing/voodoo
	name = "voodoo hat"
	desc = "A tall, dark hat wrapped in a deep red band."
	icon_state = "cg_voodoo_hat"
	worn_icon = 'modular_aphelion/modules/urban_clothing/icons/tall.dmi'
	worn_y_offset = 1
	inhand_icon_state = "that"
	hair_mask = /datum/hair_mask/standard_hat_low

/obj/item/clothing/head/urban_clothing/sand_cap
	name = "sand-coloured ball cap"
	desc = "A well-worn two-tone cap with a curved bill."
	icon_state = "cg_baseballcap"
	inhand_icon_state = "fedora"
	hair_mask = /datum/hair_mask/standard_hat_low

/obj/item/clothing/head/urban_clothing/ushanka
	name = "fur ushanka"
	desc = "A fur hat with thick ear flaps."
	icon_state = "cg_ushanka"
	inhand_icon_state = "fedora"
	hair_mask = /datum/hair_mask/standard_hat_low

/obj/item/clothing/head/urban_clothing/cowboy
	name = "leather cowboy hat"
	desc = "A brown cowboy hat with a curved brim."
	icon_state = "cg_cowboy"
	inhand_icon_state = "fedora"
	hair_mask = /datum/hair_mask/standard_hat_low

/obj/item/clothing/head/urban_clothing/top
	name = "silk top hat"
	desc = "A tall silk hat with a narrow band."
	icon_state = "cg_top"
	inhand_icon_state = "that"
	hair_mask = /datum/hair_mask/standard_hat_low

/obj/item/clothing/head/urban_clothing/hardhat
	name = "replica construction helmet"
	desc = "A lightweight imitation of a construction helmet."
	icon_state = "cg_hardhat"
	inhand_icon_state = "helmet"
	hair_mask = /datum/hair_mask/standard_hat_low

/obj/item/clothing/head/urban_clothing/bahari
	name = "Dark Mother's mask"
	desc = "An elaborate ceremonial mask decorated with trailing fabric."
	icon_state = "cg_bahari_mask"
	inhand_icon_state = "fedora"
	flags_inv = HIDEFACE | HIDEEYES | HIDESNOUT

/obj/item/clothing/head/urban_clothing/straw
	name = "woven straw hat"
	desc = "A wide-brimmed hat woven from straw."
	icon_state = "cg_strawhat"
	inhand_icon_state = "fedora"
	hair_mask = /datum/hair_mask/standard_hat_low

/obj/item/clothing/head/urban_clothing/hijab
	name = "charcoal hijab"
	desc = "A dark headscarf that drapes over the shoulders."
	icon_state = "cg_hijab"
	inhand_icon_state = "fedora"
	flags_inv = HIDEHAIR | HIDEEARS

/obj/item/clothing/head/urban_clothing/taqiyah
	name = "embroidered taqiyah"
	desc = "A light, close-fitting prayer cap."
	icon_state = "cg_taqiyah"
	inhand_icon_state = "fedora"
	hair_mask = /datum/hair_mask/standard_hat_low

/obj/item/clothing/head/urban_clothing/noddist
	name = "Noddist mask"
	desc = "A pale ceremonial mask."
	icon_state = "cg_noddist_mask"
	inhand_icon_state = "fedora"
	flags_inv = HIDEFACE | HIDEEYES | HIDESNOUT

/obj/item/clothing/head/urban_clothing/kalimavkion
	name = "kalimavkion"
	desc = "A cylindrical clerical hat."
	icon_state = "cg_kalimavkion"
	inhand_icon_state = "fedora"
	hair_mask = /datum/hair_mask/standard_hat_low

/obj/item/clothing/head/urban_clothing/veil
	name = "prayer veil"
	desc = "A light veil that drapes over the hair."
	icon_state = "cg_prayer_veil"
	inhand_icon_state = "fedora"
	flags_inv = HIDEHAIR | HIDEEARS

/obj/item/clothing/glasses/urban_clothing
	abstract_type = /obj/item/clothing/glasses/urban_clothing
	icon = 'modular_aphelion/modules/urban_clothing/icons/item.dmi'
	worn_icon = 'modular_aphelion/modules/urban_clothing/icons/worn.dmi'
	inhand_icon_state = "glasses"

/obj/item/clothing/glasses/urban_clothing/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/urban_floor_sprite)

/obj/item/clothing/glasses/urban_clothing/aviators
	abstract_type = /obj/item/clothing/glasses/urban_clothing/aviators
	desc = "A pair of thin-framed aviators with tinted lenses."
	flags_1 = IS_PLAYER_COLORABLE_1 | NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_aviators
	greyscale_config_worn = /datum/greyscale_config/urban_aviators/worn

/obj/item/clothing/glasses/urban_clothing/aviators/blue
	name = "blue tinted aviators"
	icon_state = "cg_blue"
	post_init_icon_state = "cg_blue"
	greyscale_colors = "#b6d7f6"

/obj/item/clothing/glasses/urban_clothing/aviators/pink
	name = "pink tinted aviators"
	icon_state = "cg_pink"
	post_init_icon_state = "cg_pink"
	greyscale_colors = "#efd0ec"

/obj/item/clothing/glasses/urban_clothing/aviators/white
	name = "white tinted aviators"
	icon_state = "cg_white"
	post_init_icon_state = "cg_white"
	greyscale_colors = "#e7e9e9"

/obj/item/clothing/glasses/urban_clothing/aviators/green
	name = "green tinted aviators"
	icon_state = "cg_green"
	post_init_icon_state = "cg_green"
	greyscale_colors = "#c3dad0"

/obj/item/clothing/glasses/urban_clothing/aviators/red
	name = "red tinted aviators"
	icon_state = "cg_redg"
	post_init_icon_state = "cg_redg"
	greyscale_colors = "#e36d3b"

/obj/item/clothing/glasses/urban_clothing/aviators/yellow
	name = "yellow tinted aviators"
	icon_state = "cg_yellow"
	post_init_icon_state = "cg_yellow"
	greyscale_colors = "#f4df85"

/obj/item/clothing/glasses/urban_clothing/aviators/reading
	name = "reading glasses"
	icon_state = "cg_perception"
	post_init_icon_state = "cg_perception"
	greyscale_colors = "#a3c1c7"

/obj/item/clothing/glasses/urban_clothing/sunglasses
	name = "sunglasses"
	desc = "A pair of dark sunglasses with smoky lenses. A fashion accessory with no flash protection."
	icon_state = "cg_sun"

/obj/item/clothing/mask/urban_clothing
	abstract_type = /obj/item/clothing/mask/urban_clothing
	icon = 'modular_aphelion/modules/urban_clothing/icons/item.dmi'
	worn_icon = 'modular_aphelion/modules/urban_clothing/icons/worn.dmi'
	inhand_icon_state = "gas_alt"
	flags_cover = MASKCOVERSEYES | MASKCOVERSMOUTH
	flags_inv = HIDEEARS | HIDEEYES | HIDEFACE | HIDEFACIALHAIR | HIDESNOUT

/obj/item/clothing/mask/urban_clothing/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/urban_floor_sprite)

/obj/item/clothing/mask/urban_clothing/tactical
	name = "replica tactical mask"
	desc = "A costume mask with green lenses and a dummy filter."
	icon_state = "cg_gasmask_tactical"

/obj/item/clothing/mask/urban_clothing/balaclava
	name = "knitted balaclava"
	desc = "A close-fitting dark knit mask."
	icon_state = "cg_balaclava"
	flags_cover = MASKCOVERSMOUTH
	flags_inv = HIDEFACE | HIDEFACIALHAIR | HIDESNOUT | HIDEHAIR
	inhand_icon_state = "balaclava"

/obj/item/clothing/mask/urban_clothing/respirator
	name = "replica respirator"
	desc = "A costume respirator with decorative filters."
	icon_state = "cg_respirator"

/obj/item/clothing/mask/urban_clothing/shemagh
	name = "woven shemagh"
	desc = "A woven scarf wrapped around the lower face."
	icon_state = "cg_shemagh"
	flags_cover = MASKCOVERSMOUTH
	flags_inv = HIDEFACE | HIDEFACIALHAIR | HIDESNOUT
	inhand_icon_state = "balaclava"

/obj/item/clothing/mask/urban_clothing/tragedy
	name = "tragedy mask"
	desc = "A pale theatrical mask with a mournful expression."
	icon_state = "cg_tragedy"
	flags_inv = HIDEFACE | HIDEFACIALHAIR | HIDESNOUT
	flags_cover = MASKCOVERSMOUTH
	inhand_icon_state = "s_mask"

/obj/item/clothing/mask/urban_clothing/comedy
	name = "comedy mask"
	desc = "A pale theatrical mask with a broad smile."
	icon_state = "cg_comedy"
	flags_inv = HIDEFACE | HIDEFACIALHAIR | HIDESNOUT
	flags_cover = MASKCOVERSMOUTH
	inhand_icon_state = "s_mask"

/obj/item/clothing/mask/urban_clothing/venetian
	name = "ivory Venetian mask"
	desc = "A smooth ivory-coloured masquerade mask."
	icon_state = "cg_venetian_mask"
	flags_inv = HIDEFACE | HIDEFACIALHAIR | HIDESNOUT
	flags_cover = MASKCOVERSMOUTH
	inhand_icon_state = "s_mask"

/obj/item/clothing/mask/urban_clothing/gilded
	name = "gilded Venetian mask"
	desc = "An ornate mask picked out in gold."
	icon_state = "cg_venetian_mask_fancy"
	flags_inv = HIDEFACE | HIDEFACIALHAIR | HIDESNOUT
	flags_cover = MASKCOVERSMOUTH
	inhand_icon_state = "s_mask"

/obj/item/clothing/mask/urban_clothing/jester
	name = "Venetian jester mask"
	desc = "A theatrical masquerade mask in a jester design."
	icon_state = "cg_venetian_mask_jester"
	flags_inv = HIDEFACE | HIDEFACIALHAIR | HIDESNOUT
	flags_cover = MASKCOVERSMOUTH
	inhand_icon_state = "s_mask"

/obj/item/clothing/mask/urban_clothing/bloody
	name = "bloodstained Venetian mask"
	desc = "A masquerade mask daubed with stage blood."
	icon_state = "cg_venetian_mask_scary"
	flags_inv = HIDEFACE | HIDEFACIALHAIR | HIDESNOUT
	flags_cover = MASKCOVERSMOUTH
	inhand_icon_state = "s_mask"

/obj/item/clothing/head/hooded/urban_clothing
	abstract_type = /obj/item/clothing/head/hooded/urban_clothing
	name = "hood"
	desc = "A hood attached to the garment."
	icon = 'modular_aphelion/modules/urban_clothing/icons/item.dmi'
	worn_icon = 'modular_aphelion/modules/urban_clothing/icons/worn.dmi'
	flags_inv = HIDEHAIR | HIDEEARS

/obj/item/clothing/head/hooded/urban_clothing/hoodie
	icon_state = "cg_hoodie_hood"

/obj/item/clothing/head/hooded/urban_clothing/hoodie_zim
	icon_state = "cg_hoodie_zim_hood"

/obj/item/clothing/head/hooded/urban_clothing/robe
	abstract_type = /obj/item/clothing/head/hooded/urban_clothing/robe
	flags_1 = NO_NEW_GAGS_PREVIEW_1
	greyscale_config = /datum/greyscale_config/urban_robe_hood
	greyscale_config_worn = /datum/greyscale_config/urban_robe_hood/worn

/obj/item/clothing/head/hooded/urban_clothing/robe/white
	icon_state = "cg_robes_hood"
	post_init_icon_state = "cg_robes_hood"
	greyscale_colors = /obj/item/clothing/suit/hooded/styled/urban_clothing/robe/white::greyscale_colors

/obj/item/clothing/head/hooded/urban_clothing/robe/black
	icon_state = "cg_robes_black_hood"
	post_init_icon_state = "cg_robes_black_hood"
	greyscale_colors = /obj/item/clothing/suit/hooded/styled/urban_clothing/robe/black::greyscale_colors

/obj/item/clothing/head/hooded/urban_clothing/robe/grey
	icon_state = "cg_robes_grey_hood"
	post_init_icon_state = "cg_robes_grey_hood"
	greyscale_colors = /obj/item/clothing/suit/hooded/styled/urban_clothing/robe/grey::greyscale_colors

/obj/item/clothing/head/hooded/urban_clothing/robe/darkred
	icon_state = "cg_robes_darkred_hood"
	post_init_icon_state = "cg_robes_darkred_hood"
	greyscale_colors = /obj/item/clothing/suit/hooded/styled/urban_clothing/robe/darkred::greyscale_colors

/obj/item/clothing/head/hooded/urban_clothing/robe/yellow
	icon_state = "cg_robes_yellow_hood"
	post_init_icon_state = "cg_robes_yellow_hood"
	greyscale_colors = /obj/item/clothing/suit/hooded/styled/urban_clothing/robe/yellow::greyscale_colors

/obj/item/clothing/head/hooded/urban_clothing/robe/green
	icon_state = "cg_robes_green_hood"
	post_init_icon_state = "cg_robes_green_hood"
	greyscale_colors = /obj/item/clothing/suit/hooded/styled/urban_clothing/robe/green::greyscale_colors

/obj/item/clothing/head/hooded/urban_clothing/robe/red
	icon_state = "cg_robes_red_hood"
	post_init_icon_state = "cg_robes_red_hood"
	greyscale_colors = /obj/item/clothing/suit/hooded/styled/urban_clothing/robe/red::greyscale_colors

/obj/item/clothing/head/hooded/urban_clothing/robe/purple
	icon_state = "cg_robes_purple_hood"
	post_init_icon_state = "cg_robes_purple_hood"
	greyscale_colors = /obj/item/clothing/suit/hooded/styled/urban_clothing/robe/purple::greyscale_colors

/obj/item/clothing/head/hooded/urban_clothing/robe/blue
	icon_state = "cg_robes_blue_hood"
	post_init_icon_state = "cg_robes_blue_hood"
	greyscale_colors = /obj/item/clothing/suit/hooded/styled/urban_clothing/robe/blue::greyscale_colors
