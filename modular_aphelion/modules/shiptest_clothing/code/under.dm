// Shiptest jumpsuits, trousers, shorts, skirts and dresses

// The recolourable ones get their configs and colours in greyscale.dm
/obj/item/clothing/under/cosmetic
	abstract_type = /obj/item/clothing/under/cosmetic
	can_adjust = FALSE
	female_sprite_flags = NO_FEMALE_UNIFORM
	bodyshapes_with_variations = NONE

/obj/item/clothing/under/cosmetic/prisoner_jumpsuit/light_brown
	name = "light brown prisoner jumpsuit"
	desc = "A cheap, lightweight jumpsuit in prisoner brown, with ordinary adjustable suit sensors."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "prisoner_jumpsuit_light_brown"
	worn_icon = 'modular_aphelion/modules/shiptest_clothing/icons/worn.dmi'
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	worn_icon_digi = 'modular_aphelion/modules/shiptest_clothing/icons/digi.dmi'
	can_adjust = TRUE
	inhand_icon_state = "lb_suit"

/obj/item/clothing/under/cosmetic/tango_dress/black
	name = "black tango dress"
	desc = "A silky black satin dress, traditionally made for dancing. It's light and easy to move in."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "tango_dress_black"
	worn_icon = 'modular_aphelion/modules/shiptest_clothing/icons/worn.dmi'
	body_parts_covered = CHEST|GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	worn_icon_digi = 'modular_aphelion/modules/shiptest_clothing/icons/digi.dmi'
	worn_icon_vox = 'modular_aphelion/modules/shiptest_clothing/icons/vox.dmi'
	inhand_icon_state = "wcoat"

/obj/item/clothing/under/cosmetic/formal_gown/red
	name = "red formal gown"
	desc = "A long red gown with a fitted waist and broad decorative shoulders."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "formal_gown_red"
	worn_icon = 'modular_aphelion/modules/shiptest_clothing/icons/worn.dmi'
	inhand_icon_state = "bl_suit"
	body_parts_covered = CHEST|GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	worn_icon_digi = 'modular_aphelion/modules/shiptest_clothing/icons/digi.dmi'

/obj/item/clothing/under/cosmetic/one_shoulder_dress
	name = "one shoulder dress"
	desc = "A modern black dress with only one shoulder strap. Comes with a matching pair of arm warmers."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "one_shoulder_dress"
	worn_icon = 'modular_aphelion/modules/shiptest_clothing/icons/worn.dmi'
	inhand_icon_state = "bl_suit"
	body_parts_covered = CHEST|GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	worn_icon_digi = 'modular_aphelion/modules/shiptest_clothing/icons/digi.dmi'
	// Shiptest's rolled sleeves (_s) are drawn as tg's adjusted state _d
	can_adjust = TRUE
	alt_covers_chest = TRUE

/obj/item/clothing/under/cosmetic/evening_gown/red
	name = "red evening gown"
	desc = "Fancy dress for space bar singers."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "evening_gown_red"
	worn_icon = 'modular_aphelion/modules/shiptest_clothing/icons/worn.dmi'
	inhand_icon_state = "bl_suit"
	body_parts_covered = CHEST|GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	worn_icon_digi = 'modular_aphelion/modules/shiptest_clothing/icons/digi.dmi'

/obj/item/clothing/under/cosmetic/skirt/black
	name = "black skirt"
	desc = "A black, casual skirt."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "skirt_black"
	body_parts_covered = CHEST|GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	worn_icon_digi = 'modular_aphelion/modules/shiptest_clothing/icons/digi.dmi'
	can_adjust = TRUE
	inhand_icon_state = "bl_suit"

/obj/item/clothing/under/cosmetic/skirt/blue
	name = "blue skirt"
	desc = "A blue, casual skirt."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "skirt_blue"
	body_parts_covered = CHEST|GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	worn_icon_digi = 'modular_aphelion/modules/shiptest_clothing/icons/digi.dmi'
	can_adjust = TRUE
	inhand_icon_state = "bl_suit"

/obj/item/clothing/under/cosmetic/skirt/purple
	name = "purple skirt"
	desc = "A purple, casual skirt."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "skirt_purple"
	body_parts_covered = CHEST|GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	worn_icon_digi = 'modular_aphelion/modules/shiptest_clothing/icons/digi.dmi'
	can_adjust = TRUE
	inhand_icon_state = "bl_suit"

/obj/item/clothing/under/cosmetic/skirt/red
	name = "red skirt"
	desc = "A red, casual skirt."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "skirt_red"
	body_parts_covered = CHEST|GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	worn_icon_digi = 'modular_aphelion/modules/shiptest_clothing/icons/digi.dmi'
	can_adjust = TRUE
	inhand_icon_state = "bl_suit"

/obj/item/clothing/under/cosmetic/pinafore/black
	name = "black pinafore"
	desc = "It's really just an apron that one wears over a shirt or dress. This one is black."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "pinafore_black"
	inhand_icon_state = "bl_suit"
	body_parts_covered = CHEST|GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	// Shiptest's rolled sleeves (_s) are drawn as tg's adjusted state _d
	can_adjust = TRUE
	alt_covers_chest = TRUE

/obj/item/clothing/under/cosmetic/pinafore/cerulean
	name = "cerulean pinafore"
	desc = "It's really just an apron that one wears over a shirt or dress. This one is cerulean."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "pinafore_cerulean"
	inhand_icon_state = "bl_suit"
	body_parts_covered = CHEST|GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	// Shiptest's rolled sleeves (_s) are drawn as tg's adjusted state _d
	can_adjust = TRUE
	alt_covers_chest = TRUE

/obj/item/clothing/under/cosmetic/pinafore/maroon
	name = "maroon pinafore"
	desc = "It's really just an apron that one wears over a shirt or dress. This one is maroon."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "pinafore_maroon"
	inhand_icon_state = "bl_suit"
	body_parts_covered = CHEST|GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	// Shiptest's rolled sleeves (_s) are drawn as tg's adjusted state _d
	can_adjust = TRUE
	alt_covers_chest = TRUE

/obj/item/clothing/under/cosmetic/plaid_pinafore/red
	name = "red plaid pinafore"
	desc = "It's really just an apron that one wears over a shirt or dress. This one is in red plaid."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "plaid_pinafore_red"
	inhand_icon_state = "bl_suit"
	body_parts_covered = CHEST|GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	// Shiptest's rolled sleeves (_s) are drawn as tg's adjusted state _d
	can_adjust = TRUE
	alt_covers_chest = TRUE

/obj/item/clothing/under/cosmetic/plaid_pinafore/brown
	name = "brown plaid pinafore"
	desc = "It's really just an apron that one wears over a shirt or dress. This one is in brown plaid."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "plaid_pinafore_brown"
	inhand_icon_state = "bl_suit"
	body_parts_covered = CHEST|GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	// Shiptest's rolled sleeves (_s) are drawn as tg's adjusted state _d
	can_adjust = TRUE
	alt_covers_chest = TRUE

/obj/item/clothing/under/cosmetic/plaid_pinafore/green
	name = "green plaid pinafore"
	desc = "It's really just an apron that one wears over a shirt or dress. This one is in green plaid."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "plaid_pinafore_green"
	inhand_icon_state = "bl_suit"
	body_parts_covered = CHEST|GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	// Shiptest's rolled sleeves (_s) are drawn as tg's adjusted state _d
	can_adjust = TRUE
	alt_covers_chest = TRUE

/obj/item/clothing/under/cosmetic/cargo_pants/grey
	name = "grey cargo pants"
	desc = "A pocket for every need."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "cargo_pants_grey"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN|LEGS
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION

/obj/item/clothing/under/cosmetic/cargo_pants/black
	name = "black cargo pants"
	desc = "A pocket for every need."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "cargo_pants_black"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN|LEGS
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION

/obj/item/clothing/under/cosmetic/cargo_pants/brown
	name = "brown cargo pants"
	desc = "A pocket for every need."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "cargo_pants_brown"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN|LEGS
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION

/obj/item/clothing/under/cosmetic/cargo_pants/jean
	name = "jean cargo pants"
	desc = "A pocket for every need."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "cargo_pants_jean"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN|LEGS
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION

/obj/item/clothing/under/cosmetic/cargo_pants/khaki
	name = "khaki cargo pants"
	desc = "A pocket for every need."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "cargo_pants_khaki"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN|LEGS
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION

/obj/item/clothing/under/cosmetic/cargo_pants/navy
	name = "navy cargo pants"
	desc = "A pocket for every need."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "cargo_pants_navy"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN|LEGS
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION

/obj/item/clothing/under/cosmetic/cargo_pants/olive
	name = "olive cargo pants"
	desc = "A pocket for every need."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "cargo_pants_olive"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN|LEGS
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION

/obj/item/clothing/under/cosmetic/pajama_pants/blue
	name = "blue pajama pants"
	desc = "A comfy pair of pajamas. Probably not the best for work attire."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "pajama_pants_blue"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN|LEGS
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION

/obj/item/clothing/under/cosmetic/pajama_pants/green
	name = "green pajama pants"
	desc = "A comfy pair of pajamas. Probably not the best for work attire."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "pajama_pants_green"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN|LEGS
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION

/obj/item/clothing/under/cosmetic/sweatpants/black
	name = "sweatpants"
	desc = "A pair of sweatpants, for the athletic."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "sweatpants_black"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN|LEGS
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION

/obj/item/clothing/under/cosmetic/sweatpants/blue
	name = "blue sweatpants"
	desc = "A pair of sweatpants, for the athletic."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "sweatpants_blue"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN|LEGS
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION

/obj/item/clothing/under/cosmetic/sweatpants/purple
	name = "purple sweatpants"
	desc = "A pair of sweatpants, for the athletic."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "sweatpants_purple"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN|LEGS
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION

/obj/item/clothing/under/cosmetic/sweatpants/red
	name = "red sweatpants"
	desc = "A pair of sweatpants, for the athletic."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "sweatpants_red"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN|LEGS
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION

/obj/item/clothing/under/cosmetic/sweatpants/teal
	name = "teal sweatpants"
	desc = "A pair of sweatpants, for the athletic."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "sweatpants_teal"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN|LEGS
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION

/obj/item/clothing/under/cosmetic/track_pants/grey
	name = "track pants"
	desc = "A pair of track pants, for the athletic."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "track_pants_grey"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN|LEGS
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	worn_icon_digi = 'modular_aphelion/modules/shiptest_clothing/icons/digi.dmi'

/obj/item/clothing/under/cosmetic/track_pants/blue
	name = "blue track pants"
	desc = "A pair of track pants, for the athletic."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "track_pants_blue"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN|LEGS
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION

/obj/item/clothing/under/cosmetic/track_pants/pink
	name = "pink track pants"
	desc = "A pair of track pants, for the athletic."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "track_pants_pink"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN|LEGS
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION

/obj/item/clothing/under/cosmetic/track_pants/purple
	name = "purple track pants"
	desc = "A pair of track pants, for the athletic."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "track_pants_purple"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN|LEGS
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION

/obj/item/clothing/under/cosmetic/track_pants/red
	name = "red track pants"
	desc = "A pair of track pants, for the athletic."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "track_pants_red"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN|LEGS
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION

/obj/item/clothing/under/cosmetic/track_pants/teal
	name = "teal track pants"
	desc = "A pair of track pants, for the athletic."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "track_pants_teal"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN|LEGS
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION

/obj/item/clothing/under/cosmetic/athletic_shorts/grey
	name = "grey athletic shorts"
	desc = "95% Polyester, 5% Spandex!"
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "athletic_shorts_grey"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	vox_short_legs = TRUE

/obj/item/clothing/under/cosmetic/athletic_shorts/black
	name = "black athletic shorts"
	desc = "95% Polyester, 5% Spandex!"
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "athletic_shorts_black"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	vox_short_legs = TRUE

/obj/item/clothing/under/cosmetic/athletic_shorts/blue
	name = "blue athletic shorts"
	desc = "95% Polyester, 5% Spandex!"
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "athletic_shorts_blue"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	vox_short_legs = TRUE

/obj/item/clothing/under/cosmetic/jorts/brown
	name = "brown jorts"
	desc = "Jean shorts cut from denim."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "jorts_brown"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	worn_icon_digi = 'modular_aphelion/modules/shiptest_clothing/icons/digi.dmi'
	vox_short_legs = TRUE

/obj/item/clothing/under/cosmetic/cargo_shorts/grey
	name = "cargo shorts"
	desc = "A pocket for every need on a hot day."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "cargo_shorts_grey"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	vox_short_legs = TRUE

/obj/item/clothing/under/cosmetic/cargo_shorts/brown
	name = "brown cargo shorts"
	desc = "A pocket for every need on a hot day."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "cargo_shorts_brown"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	vox_short_legs = TRUE

/obj/item/clothing/under/cosmetic/cargo_shorts/jean
	name = "jean cargo shorts"
	desc = "A pocket for every need on a hot day."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "cargo_shorts_jean"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	vox_short_legs = TRUE

/obj/item/clothing/under/cosmetic/cargo_shorts/olive
	name = "olive cargo shorts"
	desc = "A pocket for every need on a hot day."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "cargo_shorts_olive"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	vox_short_legs = TRUE

/obj/item/clothing/under/cosmetic/compression_shorts/grey
	name = "compression shorts"
	desc = "Short shorts made for blistering hot days and athletic use."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "compression_shorts_grey"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	vox_short_legs = TRUE

/obj/item/clothing/under/cosmetic/compression_shorts/blue
	name = "blue compression shorts"
	desc = "Short shorts made for blistering hot days and athletic use."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "compression_shorts_blue"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	vox_short_legs = TRUE

/obj/item/clothing/under/cosmetic/compression_shorts/brown
	name = "brown compression shorts"
	desc = "Short shorts made for blistering hot days and athletic use."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "compression_shorts_brown"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	vox_short_legs = TRUE

/obj/item/clothing/under/cosmetic/dolphin_shorts
	name = "dolphin shorts"
	desc = "Short shorts made for blistering hot days and athletic use."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "dolphin_shorts"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	worn_icon_digi = 'modular_aphelion/modules/shiptest_clothing/icons/digi.dmi'
	vox_short_legs = TRUE

/obj/item/clothing/under/cosmetic/explorer_shorts
	name = "explorer shorts"
	desc = "Bright khaki short shorts for higher humidity, hot planets."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "explorer_shorts"
	worn_icon = 'modular_aphelion/modules/shiptest_clothing/icons/worn.dmi'
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	worn_icon_digi = 'modular_aphelion/modules/shiptest_clothing/icons/digi.dmi'
	vox_short_legs = TRUE

/obj/item/clothing/under/cosmetic/athletic_shorts/green
	name = "green athletic shorts"
	desc = "95% Polyester, 5% Spandex!"
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "athletic_shorts_green"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	vox_short_legs = TRUE

/obj/item/clothing/under/cosmetic/athletic_shorts/pink
	name = "pink athletic shorts"
	desc = "95% Polyester, 5% Spandex!"
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "athletic_shorts_pink"
	inhand_icon_state = "bl_suit"
	body_parts_covered = GROIN
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	vox_short_legs = TRUE

/obj/item/clothing/under/cosmetic/engineer_jumpsuit/red
	name = "red engineer jumpsuit"
	desc = "A red engineering jumpsuit with dark trousers and utility detailing."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "engineer_jumpsuit_red"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	worn_icon_digi = 'modular_aphelion/modules/shiptest_clothing/icons/digi.dmi'
	inhand_icon_state = "bl_suit"

/obj/item/clothing/under/cosmetic/technician_jumpsuit/black_and_khaki
	name = "black and khaki technician jumpsuit"
	desc = "A black work shirt with yellow shoulder tabs and khaki trousers."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "technician_jumpsuit_black_and_khaki"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	worn_icon_digi = 'modular_aphelion/modules/shiptest_clothing/icons/digi.dmi'
	inhand_icon_state = "bl_suit"

/obj/item/clothing/under/cosmetic/chief_engineer_jumpsuit/white
	name = "white chief engineer jumpsuit"
	desc = "A white engineering jumpsuit with gold shoulder tabs and dark trousers."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "chief_engineer_jumpsuit_white"
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	worn_icon_digi = 'modular_aphelion/modules/shiptest_clothing/icons/digi.dmi'
	inhand_icon_state = "bl_suit"

/obj/item/clothing/under/cosmetic/utility_uniform/maroon
	name = "maroon utility uniform"
	desc = "A maroon work uniform with a pale collar and rugged trousers."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "utility_uniform_maroon"
	worn_icon = 'modular_aphelion/modules/shiptest_clothing/icons/worn.dmi'
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	worn_icon_digi = 'modular_aphelion/modules/shiptest_clothing/icons/digi.dmi'
	inhand_icon_state = "bl_suit"

/obj/item/clothing/under/cosmetic/polo_and_khakis/red
	name = "red polo and khaki pants"
	desc = "A non-descript and slightly suspicious looking polo paired with a respectable yet also suspicious pair of khaki pants."
	icon = 'modular_aphelion/modules/shiptest_clothing/icons/item.dmi'
	icon_state = "polo_and_khakis_red"
	worn_icon = 'modular_aphelion/modules/shiptest_clothing/icons/worn.dmi'
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	worn_icon_digi = 'modular_aphelion/modules/shiptest_clothing/icons/digi.dmi'
	inhand_icon_state = "bl_suit"

// Abstract family nodes
/obj/item/clothing/under/cosmetic/athletic_shorts
	abstract_type = /obj/item/clothing/under/cosmetic/athletic_shorts

/obj/item/clothing/under/cosmetic/cargo_pants
	abstract_type = /obj/item/clothing/under/cosmetic/cargo_pants

/obj/item/clothing/under/cosmetic/cargo_shorts
	abstract_type = /obj/item/clothing/under/cosmetic/cargo_shorts

/obj/item/clothing/under/cosmetic/chief_engineer_jumpsuit
	abstract_type = /obj/item/clothing/under/cosmetic/chief_engineer_jumpsuit

/obj/item/clothing/under/cosmetic/compression_shorts
	abstract_type = /obj/item/clothing/under/cosmetic/compression_shorts

/obj/item/clothing/under/cosmetic/engineer_jumpsuit
	abstract_type = /obj/item/clothing/under/cosmetic/engineer_jumpsuit

/obj/item/clothing/under/cosmetic/evening_gown
	abstract_type = /obj/item/clothing/under/cosmetic/evening_gown

/obj/item/clothing/under/cosmetic/formal_gown
	abstract_type = /obj/item/clothing/under/cosmetic/formal_gown

/obj/item/clothing/under/cosmetic/jorts
	abstract_type = /obj/item/clothing/under/cosmetic/jorts

/obj/item/clothing/under/cosmetic/pajama_pants
	abstract_type = /obj/item/clothing/under/cosmetic/pajama_pants

/obj/item/clothing/under/cosmetic/pinafore
	abstract_type = /obj/item/clothing/under/cosmetic/pinafore

/obj/item/clothing/under/cosmetic/plaid_pinafore
	abstract_type = /obj/item/clothing/under/cosmetic/plaid_pinafore

/obj/item/clothing/under/cosmetic/polo_and_khakis
	abstract_type = /obj/item/clothing/under/cosmetic/polo_and_khakis

/obj/item/clothing/under/cosmetic/prisoner_jumpsuit
	abstract_type = /obj/item/clothing/under/cosmetic/prisoner_jumpsuit

/obj/item/clothing/under/cosmetic/skirt
	abstract_type = /obj/item/clothing/under/cosmetic/skirt

/obj/item/clothing/under/cosmetic/sweatpants
	abstract_type = /obj/item/clothing/under/cosmetic/sweatpants

/obj/item/clothing/under/cosmetic/tango_dress
	abstract_type = /obj/item/clothing/under/cosmetic/tango_dress

/obj/item/clothing/under/cosmetic/technician_jumpsuit
	abstract_type = /obj/item/clothing/under/cosmetic/technician_jumpsuit

/obj/item/clothing/under/cosmetic/track_pants
	abstract_type = /obj/item/clothing/under/cosmetic/track_pants

/obj/item/clothing/under/cosmetic/utility_uniform
	abstract_type = /obj/item/clothing/under/cosmetic/utility_uniform
